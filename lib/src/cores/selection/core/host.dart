import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../../../components/feedback/context_menu.dart' show ElContextMenu;
import '../../popup/index.dart' show ElPopup, ElPopupState;
import '../../view/style.dart' show ElTransition;
import '../configuration/binding/toolbar.dart' show animateSelectionToolbar;
import '../configuration/binding/transition.dart';
import 'core.dart';
import 'session.dart';

/// 文档与编辑器共用的选择附属层宿主，不参与内容选区绘制。
///
/// 会话由内容端持有；本宿主只管理句柄、放大镜、工具条、右键菜单及挂载清理。
class SelectionHost extends StatefulWidget {
  /// 创建选择宿主；渲染内容尚未挂载时可先传入空会话，正文元素保持原位。
  const SelectionHost({
    super.key,
    required this.session,
    required this.handleColor,
    required this.actions,
    required this.child,
    this.enabled = true,
    this.visibility = defaultSelectionChromeVisibility,
    this.visibilityListenable,
    this.actionsListenable,
    this.transitionListenable,
    this.tapRegionGroupId,
    this.onContextMenuChanged,
    this.onHandleExtentsChanged,
    this.globalToLocal,
  });

  /// 内容端持有的唯一交互会话。
  final SelectionSession? session;

  /// 未覆写端点颜色时的句柄颜色。
  final Color handleColor;

  /// 根据当前内容与入口生成命令，移动工具条与桌面菜单可保留不同内容操作。
  final SelectionActions Function({required bool toolbar}) actions;

  /// 不随附属层更新而替换的正文。
  final Widget child;

  /// 是否允许显示附属层。
  final bool enabled;

  /// 附属能力开关。
  final SelectionChromeVisibility visibility;

  /// 文档嵌套作用域等动态开关；有值时优先于 visibility。
  final ValueListenable<SelectionChromeVisibility>? visibilityListenable;

  /// 内容能力发生变化的通知，宿主据此刷新动作可用状态。
  final Listenable? actionsListenable;

  /// 编辑根的透明度过渡；文档宿主缺省沿用平台时序。
  final ValueListenable<ElTransition?>? transitionListenable;

  /// 正文、句柄与菜单共享的点击区域标识。
  final Object? tapRegionGroupId;

  /// 菜单显隐变化，内容端可据此保留选区绘制。
  final ValueChanged<bool>? onContextMenuChanged;

  /// 句柄真实热区伸出量，供编辑器避让键盘。
  final ValueChanged<({double start, double end})>? onHandleExtentsChanged;

  /// 与已发布端点匹配的全局坐标逆变换。
  final Offset Function(Offset)? globalToLocal;

  @override
  State<SelectionHost> createState() => _SelectionHostState();
}

class _SelectionHostState extends State<SelectionHost> {
  final GlobalKey _bodyKey = GlobalKey();
  final Object _defaultTapRegionGroup = Object();
  late final ValueNotifier<SelectionActions> _toolbarActions;
  SelectionChromeMountHost? _slot;
  ElSelectionBehavior? _appearance;
  final _popupKey = GlobalKey<ElPopupState>();
  List<ContextMenuButtonItem> _items = const [];
  SelectionSession? _menuSession;
  Object? _menuToken;
  int _commandGeneration = 0;
  ValueChanged<bool>? _menuChanged;
  Timer? _chromeExit;
  bool _chromeMounted = false;
  bool _chromeActive = false;
  bool _refreshScheduled = false;
  bool _forceBuild = false;
  bool _actionsDirty = false;
  bool _inTree = true;
  int _lastMenuRequest = 0;

  Object get _tapRegionGroup => widget.tapRegionGroupId ?? _defaultTapRegionGroup;
  SelectionChromeVisibility get _visibility => widget.visibilityListenable?.value ?? widget.visibility;
  ElTransition? get _transition => widget.transitionListenable?.value;

  @override
  void initState() {
    super.initState();
    _toolbarActions = ValueNotifier(_resolveToolbarActions());
    _listen(widget);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 注入或其依赖变化后，旧菜单与旧动作不再继续持有原外观。
    _commandGeneration++;
    _closeMenu();
    _appearance = ElSelectionConfiguration.of(context);
    _actionsDirty = true;
    _requestRefresh(forceBuild: true);
  }

  @override
  void didUpdateWidget(covariant SelectionHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _unlisten(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      _commandGeneration++;
      _closeMenu();
      _lastMenuRequest = 0;
      _chromeExit?.cancel();
      _chromeExit = null;
      _chromeMounted = _chromeActive = false;
    }
    if (!widget.enabled) {
      _commandGeneration++;
      _closeMenu();
    }
    _listen(widget);
    _actionsDirty = true;
    _requestRefresh(forceBuild: true);
  }

  @override
  void deactivate() {
    _commandGeneration++;
    _inTree = false;
    _closeMenu();
    _chromeExit?.cancel();
    _chromeExit = null;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _inTree = true;
    _actionsDirty = true;
    _requestRefresh(forceBuild: true);
  }

  @override
  void dispose() {
    _inTree = false;
    _chromeExit?.cancel();
    _unlisten(widget);
    _slot?.stateListenable?.removeListener(_handleSourceChanged);
    _closeMenu();
    _toolbarActions.dispose();
    super.dispose();
  }

  void _listen(SelectionHost source) {
    source.session?.addListener(_handleSourceChanged);
    source.session?.endpointsListenable.addListener(_handleSourceChanged);
    source.session?.mobileChromeListenable.addListener(_handleSourceChanged);
    source.session?.menuRequestListenable.addListener(_handleSourceChanged);
    source.visibilityListenable?.addListener(_handleVisibilityChanged);
    source.actionsListenable?.addListener(_handleActionsChanged);
    source.transitionListenable?.addListener(_handleVisibilityChanged);
  }

  void _unlisten(SelectionHost source) {
    source.session?.removeListener(_handleSourceChanged);
    source.session?.endpointsListenable.removeListener(_handleSourceChanged);
    source.session?.mobileChromeListenable.removeListener(_handleSourceChanged);
    source.session?.menuRequestListenable.removeListener(_handleSourceChanged);
    source.visibilityListenable?.removeListener(_handleVisibilityChanged);
    source.actionsListenable?.removeListener(_handleActionsChanged);
    source.transitionListenable?.removeListener(_handleVisibilityChanged);
  }

  void _bindSlot(SelectionChromeMountHost? slot) {
    if (identical(_slot, slot)) return;
    _slot?.stateListenable?.removeListener(_handleSourceChanged);
    _slot = slot;
    slot?.stateListenable?.addListener(_handleSourceChanged);
    _requestRefresh();
  }

  void _handleSourceChanged() => _requestRefresh();
  void _handleVisibilityChanged() => _requestRefresh(forceBuild: true);

  void _handleActionsChanged() {
    _actionsDirty = true;
    _requestRefresh();
  }

  void _requestRefresh({bool forceBuild = false}) {
    if (!mounted || !_inTree) return;
    _forceBuild |= forceBuild;
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    void refresh() {
      _refreshScheduled = false;
      if (mounted && _inTree) _refresh();
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.transientCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => refresh());
      SchedulerBinding.instance.ensureVisualUpdate();
      return;
    }
    // idle 也可能正在首次挂载或同步 buildScope；通知必须等当前构建栈退出。
    // 微任务仍在下一帧之前刷新，既合并通知，也不额外推迟一帧显示选区控件。
    scheduleMicrotask(refresh);
  }

  void _refresh() {
    final session = widget.session;
    final available = widget.enabled && session != null && session.attached && (_slot?.canMount ?? true);
    if (!available || !_visibility.contextMenu || session.contextMenuOpen == false && _menuSession != null) {
      _closeMenu();
    }
    if (_actionsDirty) {
      _actionsDirty = false;
      _toolbarActions.value = _resolveToolbarActions();
    }
    final active = available && session.mobileChrome && session.endpointsListenable.value != null;
    final changed = active != _chromeActive;
    _chromeActive = active;
    if (active) {
      _chromeExit?.cancel();
      _chromeExit = null;
      if (!_chromeMounted) {
        _chromeMounted = true;
        _forceBuild = true;
      }
    } else if (_chromeMounted) {
      final transition = _transition;
      final animate =
          available && animateSelectionToolbar(_appearance ?? ElSelectionConfiguration.of(context), transition);
      if (animate) {
        _chromeExit ??= Timer(
          transition?.totalDuration ?? (_appearance ?? ElSelectionConfiguration.of(context)).toolbarExitDuration,
          () {
            _chromeExit = null;
            if (mounted && _inTree && !_chromeActive) setState(() => _chromeMounted = false);
          },
        );
      } else {
        _chromeExit?.cancel();
        _chromeExit = null;
        _chromeMounted = false;
        _forceBuild = true;
      }
    }
    if (changed || _forceBuild) {
      _forceBuild = false;
      setState(() {});
    }
    if (available) _showRequestedMenu(session);
  }

  SelectionActions _resolveToolbarActions() {
    final source = _guardedActions(widget.actions(toolbar: true), toolbar: true);
    String? selectedText;
    var textRead = false;
    String? readSelectedText() {
      if (!textRead) {
        textRead = true;
        selectedText = source.selectedText?.call();
      }
      return selectedText;
    }

    return SelectionActions(
      copy: source.copy,
      cut: source.cut,
      paste: source.paste,
      selectAll: source.selectAll,
      // 几何重建只复用当前逻辑范围的文本，内容通知才使这份惰性缓存失效。
      selectedText: source.selectedText == null ? null : readSelectedText,
      replace: source.replace,
      canCopy: source.canCopy,
      canCut: source.canCut,
      canPaste: source.canPaste,
      canSelectAll: source.canSelectAll,
      dismiss: source.dismiss,
    );
  }

  SelectionActions _guardedActions(SelectionActions source, {required bool toolbar, Object? menuToken}) {
    final session = widget.session;
    final binding = session?.backend.bindingIdentity;
    final generation = _commandGeneration;
    bool valid({bool presentation = true}) =>
        mounted &&
        _inTree &&
        widget.enabled &&
        (_slot?.canMount ?? true) &&
        generation == _commandGeneration &&
        session != null &&
        identical(widget.session, session) &&
        session.attached &&
        session.backend.enabled &&
        identical(session.backend.bindingIdentity, binding) &&
        (!presentation ||
            (toolbar
                ? session.mobileChrome && session.toolbarVisible && _visibility.toolbar
                : identical(_menuToken, menuToken) && _visibility.contextMenu));
    void invoke(ContextMenuButtonType type, VoidCallback? action, bool Function(SelectionActions) allowed) {
      if (action == null || !valid() || !allowed(widget.actions(toolbar: toolbar))) return;
      action();
      if (!toolbar || !valid(presentation: false)) return;
      if (type == ContextMenuButtonType.selectAll) {
        session!.showChrome();
      } else {
        session!.hideToolbar();
      }
    }

    return SelectionActions(
      copy: () => invoke(.copy, source.copy, (actions) => actions.canCopy),
      cut: source.cut == null ? null : () => invoke(.cut, source.cut, (actions) => actions.canCut),
      paste: source.paste == null ? null : () => invoke(.paste, source.paste, (actions) => actions.canPaste),
      selectAll: () => invoke(.selectAll, source.selectAll, (actions) => actions.canSelectAll),
      canCopy: source.canCopy,
      canCut: source.canCut,
      canPaste: source.canPaste,
      canSelectAll: source.canSelectAll,
      selectedText: source.selectedText,
      dismiss: () {
        if (!valid()) return;
        session!.hideToolbar();
        source.dismiss?.call();
      },
      // 系统动作已关闭工具条，返回时仍检查宿主身份；版本和范围由内容命令校验。
      replace: source.replace == null
          ? null
          : (value) {
              if (valid(presentation: false) && widget.actions(toolbar: toolbar).replace != null) {
                source.replace!(value);
              }
            },
    );
  }

  /// 选区动作，外观对这组动作返回空时视为关闭选区菜单。
  List<ContextMenuButtonItem> _menuActions(ElSelectionBehavior behavior, Object token) {
    final items = selectionActionItems(
      context,
      _guardedActions(widget.actions(toolbar: false), toolbar: false, menuToken: token),
      includeDisabled: true,
      onAction: (_) {
        if (identical(_menuToken, token)) _closeMenu();
      },
    );
    return items.isNotEmpty && behavior.buildContextMenu(context, items, isAbove: false) != null
        ? items
        : const <ContextMenuButtonItem>[];
  }

  void _showRequestedMenu(SelectionSession session) {
    final request = session.menuRequestListenable.value;
    if (request == null || request.id == _lastMenuRequest) return;
    _lastMenuRequest = request.id;
    _closeMenu();
    final token = Object();
    _menuToken = token;
    final behavior = _appearance ?? ElSelectionConfiguration.of(context);
    final items = request.selection && _visibility.contextMenu
        ? _menuActions(behavior, token)
        : const <ContextMenuButtonItem>[];
    final popup = _popupKey.currentState;
    if (items.isEmpty || popup == null) {
      _menuToken = null;
      return;
    }
    _items = items;
    _menuSession = session;
    popup.open(position: request.globalPosition);
    if (!popup.isOpen) _clearMenu();
  }

  void _menuVisibilityChanged(bool open) {
    if (!open) {
      _clearMenu();
      return;
    }
    _menuChanged = widget.onContextMenuChanged;
    _menuSession?.contextMenuOpen = true;
    _menuChanged?.call(true);
  }

  void _clearMenu() {
    _menuToken = null;
    final session = _menuSession;
    if (session == null) return;
    _menuSession = null;
    final changed = _menuChanged;
    _menuChanged = null;
    session.contextMenuOpen = false;
    changed?.call(false);
  }

  void _closeMenu() {
    // GlobalKey 重挂时会话已在 deactivate 清理，但弹窗 State 可能仍处于打开状态。
    if (_menuSession == null && _popupKey.currentState?.isOpen != true) return;
    _clearMenu();
    _items = const [];
    if (_inTree) _popupKey.currentState?.close(immediate: true);
  }

  Widget _buildMenu(BuildContext context) {
    final above = ElPopup.watch(context)?.geometry?.direction == AxisDirection.up;
    final menu = _appearance?.buildContextMenu(context, _items, isAbove: above);
    if (menu != null) {
      // 菜单持焦时快捷键只执行本次选区提供的动作，不转发给页面。
      final meta = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
      const keys = {
        ContextMenuButtonType.copy: LogicalKeyboardKey.keyC,
        ContextMenuButtonType.cut: LogicalKeyboardKey.keyX,
        ContextMenuButtonType.paste: LogicalKeyboardKey.keyV,
        ContextMenuButtonType.selectAll: LogicalKeyboardKey.keyA,
      };
      return CallbackShortcuts(
        bindings: {
          for (final item in _items)
            if (keys[item.type] case final key?)
              SingleActivator(key, control: !meta, meta: meta): item.onPressed ?? () {},
        },
        // 自定义外观可能没有可聚焦的条目，仍需让快捷键处于焦点路径内。
        child: Focus(autofocus: true, skipTraversal: true, child: menu),
      );
    }
    final token = _menuToken;
    scheduleMicrotask(() {
      if (mounted && identical(token, _menuToken)) _closeMenu();
    });
    return const SizedBox.shrink();
  }

  Offset _fallbackGlobalToLocal(Offset global) {
    final convert = widget.globalToLocal;
    if (convert != null) return convert(global);
    final box = _bodyKey.currentContext?.findRenderObject();
    const pad = Offset(selectionChromeOverflowPad, selectionChromeOverflowPad);
    return box is RenderBox && box.attached && box.hasSize ? box.globalToLocal(global) + pad : global + pad;
  }

  Widget _buildChrome(BuildContext context, Offset Function(Offset) globalToLocal) {
    final session = widget.session;
    if (session == null) return const SizedBox.shrink();
    final visibility = _visibility;
    final behavior = _appearance ?? ElSelectionConfiguration.of(context);
    final active = _chromeActive && !kIsWeb;
    final transition = _transition;
    final showChrome = !kIsWeb && (active || transition != null);
    return TapRegion(
      groupId: _tapRegionGroup,
      child: SelectionOverlayChrome(
        endpointsListenable: session.endpointsListenable,
        dragInfoListenable: session.dragInfoListenable,
        scrollActivityListenable: session.scrollActivityListenable,
        lineGeometryProvider: session.magnifierLineGeometry,
        globalToLocal: globalToLocal,
        behavior: behavior,
        editable: session.backend.supportsCaret,
        handleColor: widget.handleColor,
        active: active,
        transition: transition,
        showHandles:
            showChrome &&
            visibility.handles &&
            behavior.resolveShowHandles(context, editable: session.backend.supportsCaret),
        showMagnifier:
            showChrome &&
            visibility.magnifier &&
            behavior.resolveShowMagnifier(context, editable: session.backend.supportsCaret),
        showToolbar:
            !kIsWeb &&
            visibility.toolbar &&
            behavior.resolveShowToolbar(context, editable: session.backend.supportsCaret),
        toolbarActions: _toolbarActions.value,
        toolbarActionsListenable: _toolbarActions,
        toolbarVisibleListenable: session.toolbarVisibleListenable,
        onHandleTap: session.toggleToolbar,
        onHandleExtentsChanged: widget.onHandleExtentsChanged,
        onHandleDragBegin: session.beginHandleDrag,
        onHandleDragUpdate: session.updateHandleDrag,
        onHandleDragEnd: session.endHandleDrag,
        onHandleDragCancel: session.cancelHandleDrag,
      ),
    );
  }

  Widget _buildPortal(BuildContext context) {
    _bindSlot(SelectionChromeSlot.maybeOf(context));
    return SelectionChromePortal(
      visible: widget.enabled && _chromeMounted,
      fallbackGlobalToLocal: _fallbackGlobalToLocal,
      chromeBuilder: _buildChrome,
      content: TapRegion(key: _bodyKey, groupId: _tapRegionGroup, child: widget.child),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 手势由选区会话判定，菜单只负责弹层、键盘焦点及关闭。
    final content = ElContextMenu(
      popupKey: _popupKey,
      triggers: const {},
      onOpenChanged: _menuVisibilityChanged,
      popupBuilder: (context, child) => TapRegion(groupId: _tapRegionGroup, child: child),
      builder: _buildMenu,
      child: Builder(builder: _buildPortal),
    );
    return SelectionChromeSlot.maybeOf(context) == null
        ? SelectionChromeSlotHost(enabled: widget.enabled, child: content)
        : content;
  }
}
