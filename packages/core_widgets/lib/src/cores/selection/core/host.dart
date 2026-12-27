import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show ConstrainedBox, IgnorePointer;

import '../../../events/event.dart';
import '../../div/event/index.dart';
import '../../../../flutter_widgets.dart';
import '../../../foundation/viewport_bounds.dart';
import '../../../styles/selection/handle/index.dart';
import '../../../styles/selection/index.dart';
import '../../../styles/selection/magnifier/index.dart' show SelectionMagnifierBuilder;
import '../../../styles/selection/menu_state.dart';
import '../../../styles/style/style.dart' show Style, Transition;
import '../../component/index.dart';
import '../../div/index.dart';
import '../../div/render/hit_bounds.dart' show OverflowHitTestBoundary;
import '../../stack/index.dart' show Stack, Positioned;
import 'core.dart';
import 'magnifier_motion.dart';
import 'session.dart';
import 'transition.dart';

part 'chrome.dart';
part 'overlay.dart';
part 'toolbar.dart';

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

/// Fuchsia 的选区手柄和工具栏沿用 Android 的交互。
bool get _android => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.fuchsia;

/// 起手文档的样式和局部开关。context 只在 Widget 层用于把该根的主题带入浮层。
typedef SelectionStyleSource = ({
  BuildContext context,
  SelectionStyle style,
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
  final SelectionStyleSource? Function()? styleSource,
  final ValueListenable<Object?>? sourceChanges,
  final ({bool handles, bool magnifier, bool toolbar, bool contextMenu}) visibility = (
    handles: true,
    magnifier: true,
    toolbar: true,
    contextMenu: true,
  ),
  final Listenable? actionsListenable,
  final ValueListenable<Transition?>? transitionListenable,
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
  final _overlayChanges = ValueNotifier<int>(0);
  final _bodyKey = GlobalKey();
  Object get _group => widget.tapRegionGroupId ?? _bodyKey;
  SelectionSession get session => widget.session!;
  late SelectionStyle _style;
  SelectionStyleSource? get look => widget.styleSource?.call();
  // 先选起手文档的整份样式，不能用宿主的样式补齐其中的 null。
  SelectionStyle get style => look?.style ?? _style;
  bool get _menuEnabled => widget.visibility.contextMenu && look?.menu != false && style.contextMenuBuilder != null;
  bool get _allowed =>
      mounted &&
      _inTree &&
      _permitted &&
      widget.enabled &&
      !_popped &&
      widget.session != null &&
      session.attached &&
      session.backend.enabled;
  // 同一台设备可以交替使用手指和鼠标。会话在触摸选区时开启浮层，精确指针按下时收起。
  bool get _touchChrome => _allowed && !kIsWeb && session.mobileChrome && session.endpointsListenable.value != null;
  SelectionMagnifierBuilder? get magnifierBuilder =>
      widget.visibility.magnifier && look?.magnifier != false ? style.magnifierBuilder : null;
  SelectionMenuBuilder? get toolbar =>
      widget.visibility.toolbar && look?.toolbar != false ? style.floatingToolbarBuilder : null;
  SelectionHandleBuilder? get handleBuilder =>
      widget.visibility.handles && look?.handles != false ? style.handleBuilder : null;
  bool get _toolbarVisible =>
      _touchChrome &&
      toolbar != null &&
      session.toolbarVisible &&
      session.dragInfoListenable.value == null &&
      !session.scrollActivityListenable.value;
  Transition? get transition => widget.transitionListenable?.value;
  bool _permitted = true, _popped = false, _inTree = true, _pending = false, _usingOverlay = false;
  Listenable? _events;
  Timer? _exit;
  int _revision = 0, _lastMenu = 0;
  _Commands? _menu, _toolbar;
  SelectionSession? _menuSession;
  ValueChanged<bool>? _menuChanged;
  SelectionStyleSource? _previous;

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
    _style = ComponentProvider.of(context).selectionStyle;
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
    _overlayChanges.dispose();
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
      if (_allowed && session.isHandleDragInProgress && handleBuilder == null) session.endHandleDrag();
      if (_allowed) _openRequestedMenu();
      final touch = _touchChrome;
      final active = _menu != null || touch && (handleBuilder != null || toolbar != null || magnifierBuilder != null);
      if (!_allowed || active || touch) {
        _exit?.cancel();
        _exit = null;
      } else if (_portal.isShowing && _exit == null) {
        // 仅为工具栏的退场动画保留浮层，桌面触屏切回鼠标时默认立即卸载。
        final duration = transition?.totalDuration ?? (_android ? const Duration(milliseconds: 110) : Duration.zero);
        if (duration > Duration.zero) {
          _exit = Timer(duration, () {
            _exit = null;
            if (mounted && _inTree && _menu == null && !_touchChrome && _portal.isShowing) {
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
      if (visible && _wasVisible && !sourceChanged) _overlayChanges.value++;
      // PopScope 也依赖本轮菜单状态。切换菜单和工具条时，浮层可能保持可见。
      if (visible != _wasVisible || sourceChanged && visible || _blockingPop != (_menu != null)) {
        setState(() {
          _wasVisible = visible;
          _blockingPop = _menu != null;
        });
      }
    }

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      scheduleMicrotask(apply);
    }
  }

  bool _wasVisible = false, _blockingPop = false;

  void _openRequestedMenu() {
    final request = session.menuRequestListenable.value;
    if (request == null || request.id == _lastMenu) return;
    if (request.source != null && request.source != widget.sourceChanges?.value) return;
    _lastMenu = request.id;
    _closeMenu();
    if (!request.selection || !_menuEnabled) return;
    _menu = _Commands(this, false, pointer: request.globalPosition);
    _menuSession = session;
    _menuChanged = widget.onContextMenuChanged;
    _menuSession?.contextMenuOpen = true;
    _menuChanged?.call(true);
  }

  void _closeMenu() {
    _menu = null;
    _menuSession?.contextMenuOpen = false;
    _menuSession = null;
    _menuChanged?.call(false);
    _menuChanged = null;
  }

  Widget _themed(WidgetBuilder builder) {
    final source = look?.context;
    final child = Builder(builder: builder);
    return source != null && source.mounted ? InheritedTheme.captureAll(source, child) : child;
  }

  Offset local(Offset global) =>
      widget.globalToLocal?.call(global) ??
      (_bodyKey.currentContext!.findRenderObject() as RenderBox).globalToLocal(global);

  Widget _chrome(BuildContext context) {
    if (!_allowed) return const Div(style: Style(width: 0, height: 0));
    return TapRegion(
      groupId: _group,
      child: _themed(
        (context) => RepaintBoundary(
          child: ValueListenableBuilder<int>(
            valueListenable: _overlayChanges,
            builder: (context, _, _) => _allowed ? _Overlay(this, key: ObjectKey(session)) : const Div(),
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
      canPop: !_blockingPop,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _menu?.close();
        if (popped) {
          _popped = true;
          _refresh();
        }
      },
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
    );
  }
}
