import 'dart:async' show Timer;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../official_widgets.dart';
import '../../utils/haptics.dart' show ElTouchHaptics;
import '../div/event/event.dart'
    show ElEvent, ElEventConfig, ElKeyEventDetails, ElGestureDetails, ElPointerEventDetails;
import '../div/index.dart' show ElView, ElStyle;
import '../div/semantics.dart' show ElSemantics;
import '../selection/core/boundary.dart' show SelectionBarrier;
import 'geometry.dart' show ElPopupGeometry;
import 'hover_intent.dart' show ElHoverIntent, ElHoverIntentMachine;
import 'long_press_intent.dart' show ElLongPressIntent;
import 'menu_scope.dart';
import 'transition/index.dart' show ElPopupTransition, PopupLayoutTiming;

part './internal/back.dart';
part './internal/overlay_layout.dart';
part './internal/pointer.dart';
part './internal/trigger.dart';

/// 元素与指针弹窗共用的自动触发方式。
enum ElPopupTrigger {
  /// 主指针按下。
  pointerDown,

  /// 主指针点击成立。
  click,

  /// 悬停达到延迟后打开，指针模式使用最新坐标。
  hover,

  /// 鼠标右键按下。
  rightClick,

  /// 长按，默认响应手指和触控笔。
  longPress,
}

/// 元素弹窗可选的关闭时机，不改变当前焦点。
enum ElPopupDismiss {
  /// 按下面板以外的区域，包括触发元素。
  outsidePress,

  /// 目标或面板内按下 Escape。
  escape,
}

/// 弹窗相对目标的 12 个外侧方位和居中覆盖方位。
///
/// 不带后缀表示居中。Start / End 按物理边对齐，不随 RTL 翻转。
/// 下拉菜单需要跟随文字方向时使用 [bottomLeading]。
enum ElPopupPlacement {
  /// 锚上方，水平居中。
  top,

  /// 锚上方，左缘对齐。
  topStart,

  /// 锚上方，右缘对齐。
  topEnd,

  /// 锚下方，水平居中。
  bottom,

  /// 锚下方，左缘对齐。
  bottomStart,

  /// 锚下方，右缘对齐。
  bottomEnd,

  /// 锚左侧，垂直居中。
  left,

  /// 锚左侧，上缘对齐。
  leftStart,

  /// 锚左侧，下缘对齐。
  leftEnd,

  /// 锚右侧，垂直居中。
  right,

  /// 锚右侧，上缘对齐。
  rightStart,

  /// 锚右侧，下缘对齐。
  rightEnd,

  /// 面板与目标中心对齐，越界时平移回可用区域，不翻转。
  center;

  /// 在目标下方沿文字起始边对齐，LTR 取 [bottomStart]，RTL 取 [bottomEnd]。
  static ElPopupPlacement bottomLeading(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? bottomEnd : bottomStart;

  /// 主轴所在边。center 没有展开边，沿用 down 的水平交叉轴约定。
  AxisDirection get side => switch (this) {
    top || topStart || topEnd => AxisDirection.up,
    bottom || bottomStart || bottomEnd || center => AxisDirection.down,
    left || leftStart || leftEnd => AxisDirection.left,
    right || rightStart || rightEnd => AxisDirection.right,
  };

  /// 交叉轴对齐档。
  Alignment get align => switch (this) {
    topStart || bottomStart || leftStart || rightStart => Alignment.topLeft,
    topEnd || bottomEnd || leftEnd || rightEnd => Alignment.bottomRight,
    _ => Alignment.center,
  };

  /// 主轴翻到对侧后的方位，交叉轴档保持。
  ElPopupPlacement get flipped => switch (this) {
    center => center,
    top => bottom,
    topStart => bottomStart,
    topEnd => bottomEnd,
    bottom => top,
    bottomStart => topStart,
    bottomEnd => topEnd,
    left => right,
    leftStart => rightStart,
    leftEnd => rightEnd,
    right => left,
    rightStart => leftStart,
    rightEnd => leftEnd,
  };

  /// 交叉轴起止对调后的方位，居中档保持。
  ElPopupPlacement get crossFlipped => switch (this) {
    topStart => topEnd,
    topEnd => topStart,
    bottomStart => bottomEnd,
    bottomEnd => bottomStart,
    leftStart => leftEnd,
    leftEnd => leftStart,
    rightStart => rightEnd,
    rightEnd => rightStart,
    _ => this,
  };
}

/// 无外观的弹窗，共用内容构建、开闭和进退场。
///
/// 默认跟随元素，pointer 构造在指针坐标处展示。后代通过 [of] 获取状态，通过 [watch] 订阅所在面板。
class ElPopup extends StatefulWidget {
  /// 跟随 [child] 定位。默认手动开闭，可通过 [triggers] 启用自动触发。
  const ElPopup({
    super.key,
    required this.child,
    this.popupBuilder,
    required this.builder,
    this.triggers = const {},
    this.hoverIntent = const ElHoverIntent(),
    this.longPressIntent = const ElLongPressIntent(),
    this.dismissOn = const {},
    this.placement = ElPopupPlacement.bottom,
    this.overlapTarget = false,
    this.viewportPadding = const EdgeInsets.all(8),
    this.matchMinWidth = false,
    this.crossOffset = 0,
    this.offset = Offset.zero,
    this.positionBuilder,
    this.preventBack = false,
    this.onOpening,
    this.onOpenChanged,
    this.transition,
  }) : _pointer = false;

  /// 根据触发时的全局坐标定位，不读取或跟随 child 的位置和尺寸。
  const ElPopup.pointer({
    super.key,
    required this.child,
    this.popupBuilder,
    required this.builder,
    this.triggers = const {ElPopupTrigger.click},
    this.hoverIntent = const ElHoverIntent(),
    this.longPressIntent = const ElLongPressIntent(),
    this.offset = Offset.zero,
    this.viewportPadding = EdgeInsets.zero,
    this.preventBack = false,
    this.onOpening,
    this.onOpenChanged,
    this.transition,
  }) : _pointer = true,
       dismissOn = const {},
       placement = ElPopupPlacement.bottom,
       overlapTarget = false,
       matchMinWidth = false,
       crossOffset = 0,
       positionBuilder = null;

  final bool _pointer;

  /// 打开时拦截所属路由的系统返回，优先关闭最后打开的弹窗。默认不拦截。
  final bool preventBack;

  /// 元素模式的定位目标，或指针模式接收触发事件的区域。
  final Widget child;

  /// 构建外壳，例如卡片或气泡。外壳只参与整体过渡，省略时直接展示内容。
  final Widget Function(BuildContext context, Widget child)? popupBuilder;

  /// 构建外壳内的内容，整个子树共用一次 [ElPopupTransition.buildContent]。
  final WidgetBuilder builder;

  /// 元素弹窗的首选方位，默认在目标下方居中。空间不足时沿同一轴翻到对侧。
  final ElPopupPlacement placement;

  /// 从目标的同名边开始展开，例如 bottomEnd 将面板右上角对齐目标右上角。
  /// 保留空间判断与翻转。center 始终居中覆盖，[positionBuilder] 优先。
  final bool overlapTarget;

  /// 扣除安全区和键盘后额外保留的非负边距。元素模式默认四边 8，指针模式默认 0。
  final EdgeInsets viewportPadding;

  /// 元素模式下将面板最小宽度抬到目标宽度，最终受视口约束。
  final bool matchMinWidth;

  /// 元素模式沿首选方向交叉轴的偏移。
  final double crossOffset;

  /// 沿展开方向偏移面板，正值向外，负值向内。指针模式下两轴独立翻转。
  /// 元素模式仅主轴随展开方向翻转，交叉轴和居中定位按屏幕坐标偏移。
  /// 自定义定位时传给 [positionBuilder] 的目标矩形按此值平移。
  final Offset offset;

  /// 元素模式在面板测量后计算左上角，结果受可用视口约束。
  final Offset Function(Rect target, Size panel)? positionBuilder;

  /// 自动触发方式。元素模式默认为空，指针模式默认点击。空集合仅允许手动打开。
  final Set<ElPopupTrigger> triggers;

  /// [triggers] 包含 [ElPopupTrigger.hover] 时的开闭延迟与安全区域。
  /// 元素模式将目标与面板之间的间隙纳入安全区域，指针模式只检测面板。
  final ElHoverIntent hoverIntent;

  /// [triggers] 包含 [ElPopupTrigger.longPress] 时的输入设备、识别条件和自动关闭行为。
  final ElLongPressIntent longPressIntent;

  /// 元素模式额外的关闭时机。指针模式使用菜单自身的关闭规则。
  final Set<ElPopupDismiss> dismissOn;

  /// 打开前确认；指针模式提供全局位置，元素模式为 null。返回 false 取消打开。
  final bool Function(Offset? position)? onOpening;

  /// 实际开闭变化，包括外部关闭、Escape 和父浮层关闭。
  final ValueChanged<bool>? onOpenChanged;

  /// 进退场动画和时长由同一个过渡对象提供。省略时立即显示或关闭。
  final ElPopupTransition? transition;

  /// 从面板内容或过渡读取所属弹窗。触发器通过 GlobalKey 操作自己的弹窗。
  static ElPopupState of(BuildContext context) {
    final state = maybeOf(context);
    assert(state != null, '当前 context 不在 ElPopup 的面板内。');
    return state!;
  }

  /// 仅查找包裹当前内容的最近面板；不在面板中时返回 null。
  static ElPopupState? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<_PopupScope>()?.state;

  /// 在 build 中订阅当前内容所在的面板，面板外返回 null。
  /// 连续右键时退场面板保留自己的位置、定位和动画。动画进度由调用方监听。
  static ({ElPopupGeometry? geometry, Offset? position, Animation<double> animation})? watch(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PopupScope>();
    return scope == null ? null : (geometry: scope.geometry, position: scope.position, animation: scope.animation);
  }

  @override
  ElPopupState createState() => ElPopupState();
}

/// 控制弹窗并读取当前活动面板的快照。需要跟随布局变化时使用 [ElPopup.watch]。
class ElPopupState extends State<ElPopup> with TickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _panels = <_Panel>[];
  final _children = <ElPopupState>{};
  _Panel? _active;
  _PointerBehavior? _pointer;
  ElHoverIntentMachine? _hover;
  Timer? _showTimer;
  int? _releasePointer;
  int? _outsidePointer;
  ElPopupTrigger? _openedBy;
  ElPopupState? _parent;
  bool _open = false;
  _PopupBackStack? _backStack;
  int _openOrder = 0;

  /// 是否打开，退场开始时即为 false。
  bool get isOpen => _open;

  /// 活动指针面板的原始全局触发坐标；元素面板或没有面板时为 null。
  Offset? get position => _active?.position;

  /// 活动面板最近一次布局结果；尚未布局或没有面板时为 null。
  ElPopupGeometry? get geometry => _active?.geometry;

  /// 活动面板的只读进退场动画；面板移除后为 null。
  Animation<double>? get animation => _active?.animation.view;

  /// 打开弹窗；指针模式必须提供全局 position。
  ///
  /// 元素模式重复调用保持打开，退场中重开继续当前动画。指针模式换坐标时，
  /// 旧面板固定在原位置退场，新面板从头进入。
  void open({Offset? position}) {
    if (!mounted) return;
    if (widget._pointer && position == null) throw ArgumentError.notNull('position');
    if (!widget._pointer && position != null) {
      throw ArgumentError('元素模式不接收 position，请使用 ElPopup.pointer。');
    }
    if (_open && (!widget._pointer || _active?.position == position)) return;
    if (widget.onOpening?.call(position) == false || _pointer?.beforeOpen() == false) return;
    _cancelAutoClose();
    _openedBy = null;
    final wasOpen = _open;
    if (_open) _retire();
    final panel = _active ?? _createPanel(position);
    setState(() {
      panel.position = position;
      _active = panel;
      _open = true;
    });
    _parent?._children.add(this);
    _portal.show();
    _openOrder = ++_PopupBackStack.sequence;
    if (widget._pointer) {
      panel.animation.forward(from: 0);
    } else {
      panel.animation.forward();
    }
    _pointer?.afterOpen();
    if (!wasOpen) widget.onOpenChanged?.call(true);
  }

  void _retire() {
    final panel = _active;
    _active = null;
    if (panel == null) return;
    panel.target = panel.geometry?.anchorRect;
    panel.animation.reverse();
    if (panel.animation.isDismissed) _remove(panel);
  }

  _Panel _createPanel(Offset? position) {
    final panel = _Panel(
      widget,
      position,
      AnimationController(
        vsync: this,
        duration: widget.transition?.duration ?? Duration.zero,
        reverseDuration: widget.transition?.reverseDuration,
      ),
    );
    _panels.add(panel);
    panel.animation.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && (!_open || panel != _active)) _remove(panel);
    });
    return panel;
  }

  /// 关闭弹窗及其子弹窗；immediate 跳过退场并释放全部面板。
  void close({bool immediate = false}) {
    _cancelHover();
    _cancelAutoClose();
    _openedBy = null;
    if (!mounted || (!_open && (!immediate || !_portal.isShowing))) return;
    for (final child in _children.toList()) {
      child.close(immediate: true);
    }
    _pointer?.afterClose();
    final wasOpen = _open;
    setState(() => _open = false);
    if (immediate) {
      for (final panel in _panels.toList()) {
        _remove(panel);
      }
    } else {
      final panel = _active;
      panel?.animation.reverse();
      if (panel?.animation.isDismissed == true) _remove(panel!);
    }
    if (wasOpen) widget.onOpenChanged?.call(false);
  }

  /// 切换开闭，指针模式在打开时需要 position。
  void toggle({Offset? position}) => isOpen ? close() : open(position: position);

  @override
  void initState() {
    super.initState();
    if (widget._pointer) _pointer = _PointerBehavior(this);
  }

  @override
  void didUpdateWidget(ElPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._pointer != widget._pointer) {
      // 命名构造切换不会换 State，必须先释放旧模式的监听、计时器和浮层。
      close(immediate: true);
      _pointer?.dispose();
      _pointer = widget._pointer ? _PointerBehavior(this) : null;
    } else {
      final changed = !setEquals(oldWidget.triggers, widget.triggers);
      final hoverChanged = oldWidget.hoverIntent != widget.hoverIntent;
      if (changed || hoverChanged) _cancelHover();
      if (changed ||
          (_openedBy == .hover && hoverChanged) ||
          (_openedBy == .longPress && oldWidget.longPressIntent != widget.longPressIntent)) {
        _cancelAutoClose();
      }
    }
    _active?.animation.duration = widget.transition?.duration ?? Duration.zero;
    _active?.animation.reverseDuration = widget.transition?.reverseDuration;
  }

  void _remove(_Panel panel) {
    if (!mounted || !_panels.contains(panel)) return;
    if (panel == _active) _pointer?.onPanelRemoved();
    setState(() {
      _panels.remove(panel);
      if (_active == panel) _active = null;
    });
    panel.animation.dispose();
    if (_panels.isEmpty) {
      _parent?._children.remove(this);
      _hidePortal();
    }
  }

  void _hidePortal() {
    void hide() {
      if (mounted && _panels.isEmpty && _portal.isShowing) _portal.hide();
    }

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => hide());
    } else {
      hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 在构建或卸载时更新路由注册，不在 ModalRoute 遍历 PopEntry 的回调中修改集合。
    final route = _open && widget.preventBack ? ModalRoute.of(context) : null;
    if (route != _backStack?.route) {
      _backStack?.remove(this);
      _backStack = route == null ? null : _PopupBackStack.add(route, this);
    }
    final parent = ElPopup.maybeOf(context);
    if (_parent != parent) {
      _parent?._children.remove(this);
      _parent = parent;
      if (_panels.isNotEmpty) _parent?._children.add(this);
    }
    _pointer?.parent = MenuScope.maybeOf(context);
    // 仅刷新打开的面板。退场保留原内容，避免关闭回调清空菜单数据时焦点行提前卸载。
    final active = _active;
    if (_open && active != null) {
      active.content = null;
      active.configuration = widget;
    }
    final portal = widget._pointer
        ? OverlayPortal(
            controller: _portal,
            overlayLocation: OverlayChildLocation.rootOverlay,
            overlayChildBuilder: (context) => LayoutBuilder(
              builder: (context, constraints) {
                final overlay = Overlay.of(context, rootOverlay: true).context.findRenderObject()! as RenderBox;
                final viewport = ElPopupGeometry.viewport(constraints.biggest, MediaQuery.of(context));
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final panel in _panels)
                      _layoutPanel(context, panel, overlay.globalToLocal(panel.position!) & Size.zero, viewport),
                  ],
                );
              },
            ),
            child: widget.child,
          )
        : OverlayPortal.overlayChildLayoutBuilder(
            controller: _portal,
            overlayLocation: OverlayChildLocation.rootOverlay,
            overlayChildBuilder: (context, info) {
              final viewport = ElPopupGeometry.viewport(info.overlaySize, MediaQuery.of(context));
              final target = MatrixUtils.transformRect(info.childPaintTransform, Offset.zero & info.childSize);
              return Stack(
                fit: StackFit.expand,
                children: [for (final panel in _panels) _layoutPanel(context, panel, target, viewport)],
              );
            },
            child: widget.child,
          );
    // 纯手动指针弹窗由宿主处理手势，不增加触发器布局、语义或命中层。
    if (widget._pointer && widget.triggers.isEmpty) return portal;
    // 让 OverlayPortal 的语义锚点独立于触发器，避免合并时丢失弹层的遍历父节点。
    return ElView(
      semantics: ElSemantics(container: true, explicitChildNodes: true),
      event: _triggerEvent(),
      child: portal,
    );
  }

  Widget _layoutPanel(BuildContext context, _Panel panel, Rect target, Rect viewport) {
    if (panel == _active) panel.configuration = widget;
    final config = panel.configuration;
    final media = config.transition is PopupLayoutTiming ? MediaQuery.of(context) : null;
    return _OverlayLayout(
      key: ObjectKey(panel),
      pointer: config._pointer,
      direction: config.placement.side,
      centered: config.placement == .center,
      overlapTarget: config.overlapTarget,
      viewportPadding: config.viewportPadding,
      alignment: config.placement.align,
      panelOffset: config.offset,
      target: panel.target ?? target,
      viewport: viewport,
      matchMinWidth: config.matchMinWidth,
      crossOffset: config.crossOffset,
      positionBuilder: config.positionBuilder,
      followTarget: !config._pointer && panel.target == null && config.positionBuilder == null,
      onResolved: (geometry) => panel.resolve(geometry, media),
      builder: (context, geometry) => _PopupScope(
        state: this,
        animation: panel.animation.view,
        geometry: geometry,
        position: panel.position,
        child: _content(context, panel),
      ),
    );
  }

  // 动画只重建过渡层；外壳和正文各自使用所在层的 context。
  Widget _buildPanel(_Panel panel) {
    final config = panel.configuration;
    final transition = config.transition;
    final popupBuilder = config.popupBuilder;
    Widget content = Builder(builder: config.builder);
    if (transition != null) {
      content = AnimatedBuilder(
        animation: panel.animation,
        builder: (context, child) => transition.buildContent(context, panel.animation, child!),
        child: content,
      );
    }
    final popup = popupBuilder == null ? content : Builder(builder: (context) => popupBuilder(context, content));
    if (transition == null) return popup;
    return AnimatedBuilder(
      animation: panel.animation,
      builder: (context, child) => transition.build(context, panel.animation, child!),
      child: popup,
    );
  }

  Widget _content(BuildContext context, _Panel panel) {
    final active = panel == _active;
    final interactive = active && _open;
    if (active) panel.configuration = widget;
    final config = panel.configuration;
    final dismiss = _pointer?._pointerDismiss ?? MenuScope.maybeOf(context)?.pointerDismiss;
    Widget content = panel.content ??= _buildPanel(panel);
    if (config._pointer) {
      content = _pointer!.panel(panel, interactive, content);
    } else {
      content = SelectionBarrier(child: content);
      if (config.dismissOn.contains(ElPopupDismiss.outsidePress)) {
        // 面板空白处或 IgnorePointer 内容同样属于弹窗内部。
        content = TapRegion(
          groupId: this,
          behavior: HitTestBehavior.opaque,
          onTapOutside: (event) {
            if (!_open) return; // 退场期间允许下一次点击重新打开。
            // 再次按下触发器也属于外部关闭，不能让同一指针抬起时又把面板打开。
            _outsidePointer = event.pointer;
            close();
          },
          child: content,
        );
      }
    }
    return ElView(
      style: ElStyle(pointerEvents: interactive ? .auto : .none),
      child: ExcludeFocus(
        excluding: !active || (!_open && _pointer?._holdingFocus != true),
        child: ElView(
          key: panel.key,
          semantics: ElSemantics(exclude: !interactive),
          event: interactive ? _panelEvent(dismiss) : null,
          child: content,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _backStack?.remove(this);
    _parent?._children.remove(this);
    _cancelHover();
    _cancelAutoClose();
    _pointer?.dispose();
    for (final panel in _panels) {
      panel.animation.dispose();
    }
    super.dispose();
  }
}

class _Panel {
  _Panel(this.configuration, this.position, this.animation);
  ElPopup configuration;
  Offset? position;
  Rect? target;
  ElPopupGeometry? geometry;
  final AnimationController animation;
  final key = GlobalKey();
  Widget? content;

  void resolve(ElPopupGeometry next, MediaQueryData? media) {
    final first = geometry == null;
    geometry = next;
    final transition = configuration.transition;
    if (media == null || transition is! PopupLayoutTiming) return;
    final timing = transition.timings(next.panelRect.size, media);
    animation.reverseDuration = timing.leave;
    if (animation.duration == timing.enter) return;
    animation.duration = timing.enter;
    // forward 已在 open 时启动。只在首次实测时校准当前进场，过滤和滚动不能重启动画。
    if (first && animation.status == AnimationStatus.forward) animation.forward();
  }
}

class _PopupScope extends InheritedWidget {
  const _PopupScope({
    required this.state,
    required this.animation,
    required this.geometry,
    required this.position,
    required super.child,
  });

  final ElPopupGeometry? geometry;
  final Offset? position;
  final ElPopupState state;
  final Animation<double> animation;
  @override
  bool updateShouldNotify(_PopupScope oldWidget) => geometry != oldWidget.geometry || position != oldWidget.position;
}
