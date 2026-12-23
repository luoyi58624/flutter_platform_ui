import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart'
    show
        LogicalKeyboardKey,
        DefaultProcessTextService,
        SystemChannels,
        MethodChannel,
        PlatformException,
        MissingPluginException;
import 'package:url_launcher/url_launcher.dart' show LaunchMode, launchUrl;

import '../../../components/index.dart';
import '../../../official_widgets.dart';
import '../../context_menu/index.dart' show ElContextMenu;
import '../../div/index.dart';
import '../../image/index.dart' show ElImageView;
import '../../magnifier/index.dart' show ElMagnifier;
import '../../menu/item.dart';
import '../../popup/geometry.dart';
import '../../popup/index.dart' show ElPopup, ElPopupState;
import 'core.dart';
import 'magnifier_motion.dart';
import 'session.dart';
import 'transition.dart';

part 'chrome.dart';
part 'overlay.dart';
part 'toolbar.dart';

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
bool get _android => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.fuchsia;
bool get mobileSelectionPlatform => _android || _ios;

/// 只在 Widget 层解析。context 来自起手根，用于将该根主题带入浮层。
typedef SelectionFeedback = ({
  BuildContext context,
  ElComponents components,
  bool? handles,
  bool? toolbar,
  bool magnifier,
  bool menu,
  bool? dragged,
  bool? scrolling,
  bool? behind,
  Set<PointerDeviceKind>? devices,
});

class const SelectionHost({
  super.key,
  required final SelectionSession? session,
  required final Color handleColor,
  required final SelectionActions Function({required bool toolbar}) actions,
  required final Widget child,
  final bool enabled = true,
  final SelectionFeedback? Function()? feedback,
  final ValueListenable<Object?>? sourceChanges,
  final ({bool handles, bool magnifier, bool toolbar, bool contextMenu}) visibility = (
    handles: true,
    magnifier: true,
    toolbar: true,
    contextMenu: true,
  ),
  final Listenable? actionsListenable,
  final ValueListenable<ElTransition?>? transitionListenable,
  final Object? tapRegionGroupId,
  final ValueChanged<bool>? onContextMenuChanged,
  final ValueChanged<({double start, double end})>? onHandleExtentsChanged,
  final Offset Function(Offset)? globalToLocal,
}) extends StatefulWidget {
  @override
  State<SelectionHost> createState() => _SelectionHostState();
}

class _SelectionHostState extends State<SelectionHost> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _feedbackChanges = ValueNotifier<int>(0);
  final _popupKey = GlobalKey<ElPopupState>();
  final _bodyKey = GlobalKey();
  Object get _group => widget.tapRegionGroupId ?? _bodyKey;
  SelectionSession get session => widget.session!;
  late ElComponents _defaults;
  SelectionFeedback? get look => widget.feedback?.call();
  ElComponents get components => look?.components ?? _defaults;
  Widget Function(BuildContext, List<ElMenuItem>, {required bool isAbove})? get menu =>
      !widget.visibility.contextMenu || look?.menu == false ? null : components.contextMenuContentBuilder;
  bool get _allowed =>
      mounted &&
      _inTree &&
      _permitted &&
      widget.enabled &&
      !_popped &&
      widget.session != null &&
      session.attached &&
      session.backend.enabled;
  bool get _mobile => _allowed && !kIsWeb && session.mobileChrome && session.endpointsListenable.value != null;
  bool get _showByDefault => mobileSelectionPlatform || session.backend.supportsCaret;
  Widget Function(BuildContext, List<ElMenuItem>, {required bool isAbove})? get toolbar =>
      widget.visibility.toolbar && (look?.toolbar ?? _showByDefault) ? components.floatingToolbarBuilder : null;
  ({Widget child, Size size, Offset anchor})? Function(
    BuildContext, {
    required ElHandleDirection direction,
    required Color color,
    required double stemLength,
  })?
  get handles => widget.visibility.handles && (look?.handles ?? _showByDefault) ? components.handleBuilder : null;
  bool get _toolbarVisible =>
      _mobile &&
      toolbar != null &&
      session.toolbarVisible &&
      session.dragInfoListenable.value == null &&
      !session.scrollActivityListenable.value;
  ElTransition? get transition => widget.transitionListenable?.value;
  bool _permitted = true, _popped = false, _inTree = true, _pending = false, _usingOverlay = false;
  Listenable? _events;
  Timer? _exit;
  int _revision = 0, _lastMenu = 0, _opening = 0;
  _Commands? _menu, _toolbar;
  SelectionSession? _menuSession;
  ValueChanged<bool>? _menuChanged;
  SelectionFeedback? _previous;

  void _bind(SelectionHost? old) {
    _events?.removeListener(_refresh);
    old?.actionsListenable?.removeListener(_invalidate);
    final s = widget.session;
    _events = Listenable.merge([
      s,
      s?.mobileChromeListenable,
      s?.endpointsListenable,
      s?.toolbarVisibleListenable,
      s?.dragInfoListenable,
      s?.scrollActivityListenable,
      s?.menuRequestListenable,
      widget.sourceChanges,
      widget.transitionListenable,
    ])..addListener(_refresh);
    widget.actionsListenable?.addListener(_invalidate);
    _refresh();
  }

  @override
  void initState() {
    super.initState();
    _bind(null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _defaults = ElComponentProvider.of(context);
    _permitted = SelectionChromeSlotHost.allows(context);
    _usingOverlay = Overlay.maybeOf(context) != null;
    _invalidate();
  }

  @override
  void didUpdateWidget(SelectionHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session || !widget.enabled) {
      _lastMenu = 0;
      _invalidate();
      _closeMenu();
    }
    _bind(oldWidget);
  }

  @override
  void deactivate() {
    _inTree = false;
    _revision++;
    _closeMenu();
    _exit?.cancel();
    _exit = null;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _inTree = true;
    _refresh();
  }

  @override
  void dispose() {
    _events?.removeListener(_refresh);
    widget.actionsListenable?.removeListener(_invalidate);
    _exit?.cancel();
    _feedbackChanges.dispose();
    super.dispose();
  }

  void _invalidate() {
    _revision++;
    _toolbar = null;
    _refresh();
  }

  void _refresh() {
    if (!_inTree || !mounted) return;
    // build 期间旧的编辑器布局可能已经移出树。只读会话信号，几何检查留到帧末。
    final s = widget.session;
    if (s == null || !s.toolbarVisible || s.dragInfoListenable.value != null || s.scrollActivityListenable.value) {
      _toolbar = null;
    }
    if (_pending) return;
    _pending = true;
    void apply() {
      _pending = false;
      if (!mounted || !_inTree) return;
      final sourceChanged = _previous != look;
      if (sourceChanged) {
        _previous = look;
        _revision++;
        _toolbar = null;
      }
      if (_menu != null && (!_menu!.valid || !session.contextMenuOpen)) _closeMenu();
      if (_allowed && session.isHandleDragInProgress && handles == null) session.endHandleDrag();
      final active =
          _mobile &&
          (handles != null ||
              toolbar != null ||
              widget.visibility.magnifier && look?.magnifier != false && components.magnifierBuilder != null);
      if (!_allowed || _mobile) {
        _exit?.cancel();
        _exit = null;
      } else if (_portal.isShowing && _exit == null) {
        final duration = transition?.totalDuration ?? (_ios ? Duration.zero : const Duration(milliseconds: 110));
        if (duration > Duration.zero) {
          _exit = Timer(duration, () {
            _exit = null;
            if (mounted && _inTree && !_mobile && _portal.isShowing) {
              _portal.hide();
              _refresh();
            }
          });
        }
      }
      final visible = active || _exit != null;
      if (!visible && _wasVisible) widget.onHandleExtentsChanged?.call((start: 0, end: 0));
      if (_usingOverlay && _portal.isShowing != visible) _portal.toggle();
      // 位移只更新浮层。不要为每个指针事件重新构建正文、焦点和菜单。
      if (visible && _wasVisible && !sourceChanged) _feedbackChanges.value++;
      if (visible != _wasVisible || sourceChanged && visible) setState(() => _wasVisible = visible);
      if (_allowed) _openRequestedMenu();
    }

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      scheduleMicrotask(apply);
    }
  }

  bool _wasVisible = false;

  void _openRequestedMenu() {
    final request = session.menuRequestListenable.value;
    if (request == null || request.id == _lastMenu) return;
    if (request.source != null && request.source != widget.sourceChanges?.value) return;
    _lastMenu = request.id;
    _closeMenu();
    if (!request.selection || menu == null) return;
    _menu = _Commands(this, false);
    _menuSession = session;
    _popupKey.currentState?.open(position: request.globalPosition);
    if (_popupKey.currentState?.isOpen != true) _clearMenu();
  }

  void _menuVisibilityChanged(bool open) {
    if (!open) return _clearMenu();
    _menuChanged = widget.onContextMenuChanged;
    _menuSession?.contextMenuOpen = true;
    _menuChanged?.call(true);
  }

  void _clearMenu() {
    _menu = null;
    _menuSession?.contextMenuOpen = false;
    _menuSession = null;
    _menuChanged?.call(false);
    _menuChanged = null;
  }

  void _closeMenu() {
    _clearMenu();
    if (_inTree && _popupKey.currentState?.isOpen == true) _popupKey.currentState?.close(immediate: true);
  }

  Widget _themed(WidgetBuilder builder) {
    final source = look?.context;
    final child = Builder(builder: builder);
    return source != null && source.mounted ? InheritedTheme.captureAll(source, child) : child;
  }

  Widget _buildMenu(BuildContext context) => _themed((context) {
    final commands = _menu;
    final builder = menu;
    if (commands == null || builder == null) return const ElView(style: ElStyle(width: 0, height: 0));
    final above = ElPopup.watch(context)?.geometry?.direction == AxisDirection.up;
    final meta = _ios || defaultTargetPlatform == TargetPlatform.macOS;
    const keys = {
      ContextMenuButtonType.copy: LogicalKeyboardKey.keyC,
      ContextMenuButtonType.cut: LogicalKeyboardKey.keyX,
      ContextMenuButtonType.paste: LogicalKeyboardKey.keyV,
      ContextMenuButtonType.selectAll: LogicalKeyboardKey.keyA,
    };
    return CallbackShortcuts(
      bindings: {
        for (final item in commands.items.entries)
          SingleActivator(keys[item.key]!, control: !meta, meta: meta): item.value ?? () {},
      },
      child: FocusScope(autofocus: true, child: builder(context, commands.labels(context), isAbove: above)),
    );
  });

  Offset local(Offset global) =>
      widget.globalToLocal?.call(global) ??
      (_bodyKey.currentContext!.findRenderObject() as RenderBox).globalToLocal(global);

  Widget _chrome(BuildContext context) {
    if (!_allowed) return const ElView(style: ElStyle(width: 0, height: 0));
    return TapRegion(
      groupId: _group,
      child: _themed(
        (context) => RepaintBoundary(
          child: ValueListenableBuilder<int>(
            valueListenable: _feedbackChanges,
            builder: (context, _, _) => _allowed ? _Overlay(this, key: ObjectKey(session)) : const ElView(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = CompositedTransformTarget(
      link: _link,
      child: TapRegion(key: _bodyKey, groupId: _group, child: widget.child),
    );
    return PopScope<Object?>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) {
          _popped = true;
          _refresh();
        }
      },
      child: ElContextMenu(
        popupKey: _popupKey,
        triggers: const {},
        onOpenChanged: _menuVisibilityChanged,
        popupBuilder: (context, child) => TapRegion(groupId: _group, child: child),
        builder: _buildMenu,
        child: _usingOverlay
            ? OverlayPortal(
                controller: _portal,
                overlayLocation: OverlayChildLocation.rootOverlay,
                overlayChildBuilder: _chrome,
                child: body,
              )
            : Stack(
                fit: StackFit.passthrough,
                clipBehavior: Clip.none,
                children: [
                  body,
                  if (_wasVisible) Positioned.fill(child: _chrome(context)),
                ],
              ),
      ),
    );
  }
}
