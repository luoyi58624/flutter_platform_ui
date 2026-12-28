import 'dart:async' show Timer;
import 'dart:math' as math;

import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/foundation.dart' show internal, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent;
import 'package:flutter/widgets.dart' as flutter show Listener;

import '../../../flutter_widgets.dart';
import '../../extensions/axis.dart' show AxisDirectionExt;
import '../../extensions/geometry.dart' show OffsetExt;
import '../../foundation/focus/focus.dart' show FocusUtil;
import '../../foundation/haptics.dart' show TouchHaptics;
import '../../foundation/shortcut/shortcut.dart' show Shortcut;
import '../../foundation/viewport_bounds.dart' show ViewportBounds;
import '../../styles/style/style.dart' show Style;
import '../../events/event.dart' show Event, EventConfig;
import '../div/event/index.dart' show EventEngin, GestureDetails, KeyEventDetails, PointerEventDetails;
import '../div/index.dart' show Div, Semantics;
import '../div/render/hit_bounds.dart' show OverflowHitTestBoundary;
import '../selection/index.dart' show SelectionBarrier;
import '../stack/index.dart' show Stack;
import 'geometry.dart' show PopupGeometry;
import 'hover_intent.dart' show HoverIntent, HoverIntentMachine;
import 'long_press_intent.dart' show LongPressIntent;
import 'transition/index.dart' show PopupExitFollower, PopupTransition, PopupLayoutTiming;

part 'internal/back.dart';
part 'internal/overlay_layout.dart';
part 'internal/passive_escape.dart';
part 'internal/pointer.dart';
part 'internal/pointer_scope.dart';
part 'internal/trigger.dart';

/// 元素与指针弹窗共用的自动触发方式。
enum PopupTrigger {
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
enum PopupDismiss {
  /// 按下面板以外的区域，包括触发元素。
  outsidePress,

  /// 目标或面板内按下 Escape。悬停、长按自动打开的元素提示无需先移入焦点。
  escape,
}

/// 弹窗相对目标的 12 个外侧方位和居中覆盖方位。
///
/// 不带后缀表示居中。Start / End 按物理边对齐，不随 RTL 翻转。
/// 下拉菜单需要跟随文字方向时使用 [bottomLeading]。
enum PopupPlacement {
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
  static PopupPlacement bottomLeading(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? bottomEnd : bottomStart;

  /// 主轴所在边。center 没有展开边，沿用 down 的水平交叉轴约定。
  AxisDirection get side => switch (this) {
    top || topStart || topEnd => AxisDirection.up,
    bottom || bottomStart || bottomEnd || center => AxisDirection.down,
    left || leftStart || leftEnd => AxisDirection.left,
    right || rightStart || rightEnd => AxisDirection.right,
  };

  /// 将目标与面板的间距转换为 [Popup.offset]。翻转由弹窗处理，居中时不偏移。
  Offset spacingOffset(double spacing) {
    if (this == center) return Offset.zero;
    return side.isVertical ? Offset(0, spacing) : Offset(spacing, 0);
  }

  /// 交叉轴对齐档。
  Alignment get align => switch (this) {
    topStart || bottomStart || leftStart || rightStart => Alignment.topLeft,
    topEnd || bottomEnd || leftEnd || rightEnd => Alignment.bottomRight,
    _ => Alignment.center,
  };

  /// 主轴翻到对侧后的方位，交叉轴档保持。
  PopupPlacement get flipped => switch (this) {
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
  PopupPlacement get crossFlipped => switch (this) {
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
class Popup extends StatefulWidget {
  /// 跟随 [child] 定位。默认手动开闭，可通过 [triggers] 启用自动触发。
  const Popup({
    super.key,
    required this.child,
    this.popupBuilder,
    required this.builder,
    this.triggers = const {},
    this.hoverIntent = const HoverIntent(),
    this.longPressIntent = const LongPressIntent(),
    this.dismissOn = const {},
    this.placement = PopupPlacement.bottom,
    this.overlapTarget = false,
    this.viewportPadding = const EdgeInsets.all(8),
    this.matchMinWidth = false,
    this.anchorPolicy,
    this.crossOffset = 0,
    this.offset = Offset.zero,
    this.heightLimitBuilder,
    this.positionBuilder,
    this.preventBack = false,
    this.onOpening,
    this.onOpenChanged,
    this.transition,
  }) : _pointer = false;

  /// 根据触发时的全局坐标定位，不读取或跟随 child 的位置和尺寸。
  ///
  /// 同一时刻只保留一组活动的指针弹窗。同级指针弹窗互斥，嵌套的元素弹窗
  /// 不参与互斥，但面板内的按下和滚动仍算整组内部操作。
  const Popup.pointer({
    super.key,
    required this.child,
    this.popupBuilder,
    required this.builder,
    this.triggers = const {PopupTrigger.click},
    this.hoverIntent = const HoverIntent(),
    this.longPressIntent = const LongPressIntent(),
    this.offset = Offset.zero,
    this.viewportPadding = EdgeInsets.zero,
    this.preventBack = false,
    this.onOpening,
    this.onOpenChanged,
    this.transition,
  }) : _pointer = true,
       dismissOn = const {},
       placement = PopupPlacement.bottom,
       overlapTarget = false,
       matchMinWidth = false,
       anchorPolicy = null,
       crossOffset = 0,
       heightLimitBuilder = null,
       positionBuilder = null;

  final bool _pointer;

  /// 打开时拦截所属路由的系统返回，优先关闭最后打开的弹窗。默认不拦截。
  final bool preventBack;

  /// 元素模式的定位目标，或指针模式接收触发事件的区域。
  final Widget child;

  /// 构建外壳，例如卡片或气泡。外壳只参与整体过渡，省略时直接展示内容。
  final Widget Function(BuildContext context, Widget child)? popupBuilder;

  /// 构建外壳内的内容，整个子树共用一次 [PopupTransition.buildContent]。
  final WidgetBuilder builder;

  /// 元素弹窗的首选方位，默认在目标下方居中。空间不足时沿同一轴翻到对侧。
  final PopupPlacement placement;

  /// 从目标的同名边开始展开，例如 bottomEnd 将面板右上角对齐目标右上角。
  /// 保留空间判断与翻转。center 始终居中覆盖，[positionBuilder] 优先。
  final bool overlapTarget;

  /// 扣除安全区和键盘后额外保留的非负边距。元素模式默认四边 8，指针模式默认 0。
  final EdgeInsets viewportPadding;

  /// 元素模式下将面板最小宽度抬到目标宽度，最终受视口约束。
  final bool matchMinWidth;

  /// 提示类浮层的锚点策略。目标完全被祖先裁剪时可隐藏但不关闭；
  /// 横向可换行内容可指定侧栏宽度下限，两侧都放不下时改为垂直定位。
  /// 可滚动面板设置 minPanelHeight 后，较宽裕一侧放得下最小内容时，限制高度以露出锚点。
  /// 普通弹窗默认不检查局部裁剪，不收窄、不换轴、不限制高度。
  @internal
  final ({bool hideWhenClipped, double? sideWidthFloor, double? minPanelHeight})? anchorPolicy;

  /// 元素模式沿首选方向交叉轴的偏移。
  final double crossOffset;

  /// 沿展开方向偏移面板，正值向外，负值向内。指针模式下两轴独立翻转。
  /// 元素模式仅主轴随展开方向翻转，交叉轴和居中定位按屏幕坐标偏移。
  /// 自定义定位时传给 [positionBuilder] 的目标矩形按此值平移。
  final Offset offset;

  /// 自定义定位在测量前按目标和安全视口限高。与 [positionBuilder] 使用同一坐标系，
  /// 例如选择器需要先给虚拟列表分配选中行上下的空间，再在同一帧定位面板。
  @internal
  final double Function(Rect target, Rect viewport)? heightLimitBuilder;

  /// 元素模式在面板测量后计算左上角，结果受可用视口约束。
  final Offset Function(Rect target, Size panel)? positionBuilder;

  /// 自动触发方式。元素模式默认为空，指针模式默认点击。空集合仅允许手动打开。
  final Set<PopupTrigger> triggers;

  /// [triggers] 包含 [PopupTrigger.hover] 时的开闭延迟与安全区域。
  /// 元素模式将目标与面板之间的间隙纳入安全区域，指针模式只检测面板。
  final HoverIntent hoverIntent;

  /// [triggers] 包含 [PopupTrigger.longPress] 时的输入设备、识别条件和自动关闭行为。
  final LongPressIntent longPressIntent;

  /// 元素模式额外的关闭时机。指针模式在整组面板外按下或滚动时关闭。
  final Set<PopupDismiss> dismissOn;

  /// 打开前确认；指针模式提供全局位置，元素模式为 null。返回 false 取消打开。
  final bool Function(Offset? position)? onOpening;

  /// 实际开闭变化，包括外部关闭、Escape 和父浮层关闭。
  final ValueChanged<bool>? onOpenChanged;

  /// 进退场动画和时长由同一个过渡对象提供。省略时立即显示或关闭。
  final PopupTransition? transition;

  /// 从面板内容或过渡读取所属弹窗。触发器通过 GlobalKey 操作自己的弹窗。
  static PopupState of(BuildContext context) {
    final state = maybeOf(context);
    assert(state != null, '当前 context 不在 Popup 的面板内。');
    return state!;
  }

  /// 仅查找包裹当前内容的最近面板；不在面板中时返回 null。
  static PopupState? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<_PopupScope>()?.state;

  /// 限高面板已占满本次可用高度。只在最终布局时启用正文滚动，不用预排两次文字。
  @internal
  static bool reachesHeightLimit(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PopupScope>()?.atHeightLimit ?? false;

  /// 在 build 中订阅当前内容所在的面板，面板外返回 null。
  /// 连续右键时退场面板保留自己的位置、定位和动画。动画进度由调用方监听。
  static ({PopupGeometry? geometry, Offset? position, Animation<double> animation})? watch(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PopupScope>();
    return scope == null ? null : (geometry: scope.geometry, position: scope.position, animation: scope.animation);
  }

  @override
  PopupState createState() => PopupState();
}

/// 控制弹窗并读取当前活动面板的快照。需要跟随布局变化时使用 [Popup.watch]。
class PopupState extends State<Popup> with TickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _panels = <_Panel>[];
  final _children = <PopupState>{};
  _Panel? _active;
  _PointerBehavior? _pointer;
  HoverIntentMachine? _hover;
  Timer? _showTimer;
  int? _releasePointer;
  int? _readingPointer;
  int? _hoverDragPointer;
  int? _outsidePointer;
  PopupTrigger? _openedBy;
  PopupState? _parent;
  bool _open = false;
  _PopupBackStack? _backStack;
  int _openOrder = 0;

  /// 是否打开，退场开始时即为 false。
  bool get isOpen => _open;

  /// 由复合控件接管提示的退出，例如虚拟行需要同步回收标签。仅本次打开有效。
  @internal
  void setPreviewEscape(VoidCallback? dismiss) {
    if (!isOpen || dismiss == null) {
      PassiveEscape.remove(this);
    } else {
      PassiveEscape.add(this, dismiss);
    }
  }

  /// 活动指针面板的原始全局触发坐标；元素面板或没有面板时为 null。
  Offset? get position => _active?.position;

  /// 活动面板最近一次布局结果；尚未布局或没有面板时为 null。
  PopupGeometry? get geometry => _active?.geometry;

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
      throw ArgumentError('元素模式不接收 position，请使用 Popup.pointer。');
    }
    if (_open && (!widget._pointer || _active?.position == position)) return;
    if (widget.onOpening?.call(position) == false || _pointer?.beforeOpen() == false) return;
    _cancelAutoClose();
    _openedBy = null;
    final wasOpen = _open;
    // 退场中重开会复用面板，先释放只为上一轮淡出保留的子浮层。
    if (!wasOpen && _children.isNotEmpty) {
      for (final child in _children.toList()) {
        if (child._active?.exitOpacity != null) child.close(immediate: true);
      }
    }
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
  void close({bool immediate = false}) => _close(immediate: immediate);

  /// 关闭时立即撤销整棵子树的交互。仅显式跟随退场的子层保留画面，随父浮层一起卸载。
  void _close({bool immediate = false, Animation<double>? parentExit}) {
    _cancelHover();
    _cancelAutoClose();
    _openedBy = null;
    if (!mounted || (!_open && !_portal.isShowing)) return;
    if (!_open && !immediate && parentExit == null) return;
    PassiveEscape.remove(this);
    final panel = _active;
    if (_children.isNotEmpty) _closeChildren(immediate ? null : panel?.animation, parentExit);
    _pointer?.afterClose();
    final wasOpen = _open;
    setState(() => _open = false);
    if (immediate) {
      for (final panel in _panels.toList()) {
        _remove(panel);
      }
    } else if (parentExit != null && panel != null) {
      // 不反转子层动画：父层可能也在使用该进度计算自身尺寸。
      panel.animation.stop();
      panel.exitOpacity = parentExit;
    } else {
      panel?.animation.reverse();
      if (panel?.animation.isDismissed == true) _remove(panel!);
    }
    if (wasOpen) widget.onOpenChanged?.call(false);
  }

  /// 独立 Overlay 不会继承父面板的透明度。只在第一层计算淡出进度，深层直接复用。
  void _closeChildren(AnimationController? animation, Animation<double>? parentExit) {
    final animated =
        animation != null && animation.value > 0 && (animation.reverseDuration ?? animation.duration) != Duration.zero;
    for (final child in _children.toList()) {
      final transition = child.widget.transition;
      if (transition is PopupExitFollower && child._active != null && (parentExit != null || animated)) {
        child._close(parentExit: parentExit ?? transition.followExit(animation!.view));
      } else {
        child.close(immediate: true);
      }
    }
  }

  /// 切换开闭，指针模式在打开时需要 position。
  void toggle({Offset? position}) => isOpen ? close() : open(position: position);

  @override
  void initState() {
    super.initState();
    if (widget._pointer) _pointer = _PointerBehavior(this);
  }

  @override
  void didUpdateWidget(Popup oldWidget) {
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
      if (_open && (changed || !setEquals(oldWidget.dismissOn, widget.dismissOn))) _syncEscape();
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
    final parent = Popup.maybeOf(context);
    if (_parent != parent) {
      _parent?._children.remove(this);
      _parent = parent;
      if (_panels.isNotEmpty) _parent?._children.add(this);
    }
    // 仅刷新打开的面板。退场保留原内容，避免关闭回调清空数据时焦点控件提前卸载。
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
                final root = Overlay.of(context, rootOverlay: true);
                final overlay = root.context.findRenderObject()! as RenderBox;
                final viewport = ViewportBounds.overlay(context, constraints.biggest, root: root);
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
              final viewport = ViewportBounds.overlay(context, info.overlaySize);
              final anchor = MatrixUtils.transformRect(info.childPaintTransform, Offset.zero & info.childSize);
              final hideWhenClipped = widget.anchorPolicy?.hideWhenClipped == true;
              // KeepAlive 缓存桶中的 Sliver 子项没有有效绘制变换，不把 NaN 传入定位与箭头计算。
              final target = hideWhenClipped && !anchor.isFinite ? _active?.geometry?.anchorRect ?? Rect.zero : anchor;
              final stack = Stack(
                fit: StackFit.expand,
                children: [for (final panel in _panels) _layoutPanel(context, panel, target, viewport)],
              );
              if (!hideWhenClipped) return stack;
              return Visibility(visible: _anchorVisible(anchor), maintainState: true, child: stack);
            },
            child: widget.child,
          );
    // 纯手动指针弹窗由宿主处理手势，不增加触发器布局、语义或命中层。
    if (widget._pointer && widget.triggers.isEmpty) return portal;
    // 让 OverlayPortal 的语义锚点独立于触发器，避免合并时丢失弹层的遍历父节点。
    return Div(
      semantics: const Semantics(container: true, explicitChildNodes: true),
      event: _triggerEvent(),
      child: portal,
    );
  }

  /// 在已有的 Portal 布局回调内检查触发元素，不裁剪浮层本身。嵌套视口可能各自
  /// 带有缩放或平移，须在根 Overlay 的同一坐标系求交。Clip.none 不提供裁剪矩形。
  bool _anchorVisible(Rect anchor) {
    if (!anchor.isFinite) return false;
    final overlay = Overlay.of(context, rootOverlay: true).context.findRenderObject();
    var visible = anchor;
    for (var child = context.findRenderObject(); child != null; child = child.parent) {
      final parent = child.parent;
      if (parent == null || parent == overlay) break;
      final clip = parent.describeApproximatePaintClip(child);
      if (clip == null) continue;
      final bounds = MatrixUtils.transformRect(parent.getTransformTo(overlay), clip);
      if (!bounds.isFinite) return false;
      if (anchor.isEmpty) {
        if (!bounds.contains(anchor.center)) return false;
      } else {
        visible = visible.intersect(bounds);
        if (visible.isEmpty) return false;
      }
    }
    return true;
  }

  Widget _layoutPanel(BuildContext context, _Panel panel, Rect target, Rect viewport) {
    if (panel == _active) panel.configuration = widget;
    final config = panel.configuration;
    final media = config.transition is PopupLayoutTiming ? MediaQuery.of(context) : null;
    final anchor = panel.target ?? target;
    var placement = config.placement;
    var offset = config.offset;
    double? sideWidth;
    double? heightLimit;
    late final bounds = _OverlayLayout.paddedViewport(viewport, config.viewportPadding);
    if (config.anchorPolicy?.sideWidthFloor case final floor? when placement.side.isHorizontal) {
      final space = math.max(anchor.left - bounds.left, bounds.right - anchor.right) - offset.dx;
      if (space >= floor) {
        sideWidth = space;
      } else {
        // 只切换首选轴，实际方位、箭头和动画起点仍使用同一次布局的几何结果。
        placement = .top;
        offset = placement.spacingOffset(offset.dx);
      }
    }
    if (config.heightLimitBuilder case final limit?) {
      heightLimit = limit(anchor.shift(offset), bounds).clamp(0.0, bounds.height);
    } else if (config.anchorPolicy?.minPanelHeight case final minimum?
        when placement != PopupPlacement.center && config.positionBuilder == null && !config.overlapTarget) {
      final gap = placement.side.isVertical ? offset.dy : offset.dx;
      final space = math.max(anchor.top - bounds.top, bounds.bottom - anchor.bottom) - gap;
      if (space >= minimum || minimum == 0) {
        heightLimit = placement.side.isVertical ? space.clamp(0.0, bounds.height) : bounds.height;
      }
    }
    return _OverlayLayout(
      key: ObjectKey(panel),
      pointer: config._pointer,
      direction: placement.side,
      centered: placement == .center,
      overlapTarget: config.overlapTarget,
      viewportPadding: config.viewportPadding,
      alignment: placement.align,
      panelOffset: offset,
      target: anchor,
      viewport: viewport,
      matchMinWidth: config.matchMinWidth,
      sideWidth: sideWidth,
      heightLimit: heightLimit,
      crossOffset: config.crossOffset,
      positionBuilder: config.positionBuilder,
      followTarget: !config._pointer && panel.target == null && config.positionBuilder == null,
      onResolved: (geometry) => panel.resolve(geometry, media),
      builder: (_, geometry) {
        final limit =
            config.anchorPolicy?.minPanelHeight != null &&
            geometry != null &&
            geometry.panelRect.height >= (heightLimit ?? bounds.height);
        return _PopupScope(
          state: this,
          atHeightLimit: limit,
          animation: panel.animation.view,
          geometry: geometry,
          position: panel.position,
          child: _content(panel, limit),
        );
      },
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

  /// 滚动接管手势会取消父级 Div 的指针序列。只在限高面板上观察原始松手，
  /// 否则开始拖动就会提前结束长按提示。悬停已接管或手动打开时没有计时器。
  void _pauseReading(PointerDownEvent event) {
    if (_openedBy != PopupTrigger.longPress || _showTimer?.isActive != true) return;
    _cancelAutoClose();
    _readingPointer = event.pointer;
  }

  void _finishReading(PointerEvent event) {
    if (event.pointer != _readingPointer) return;
    _readingPointer = null;
    _autoCloseAfter(widget.longPressIntent.showDuration);
  }

  Widget _content(_Panel panel, bool atHeightLimit) {
    final active = panel == _active;
    final interactive = active && _open;
    if (active) panel.configuration = widget;
    final config = panel.configuration;
    Widget content = panel.content ??= _buildPanel(panel);
    if ((atHeightLimit || _readingPointer != null) && !config.longPressIntent.keepOpenOnPress) {
      content = flutter.Listener(
        onPointerDown: _pauseReading,
        onPointerUp: _finishReading,
        onPointerCancel: _finishReading,
        child: content,
      );
    }
    if (config._pointer) {
      content = _pointer!.panel(panel, interactive, content);
    } else {
      content = SelectionBarrier(child: content);
      if (config.transition is PopupExitFollower) {
        content = FadeTransition(opacity: panel.exitOpacity ?? kAlwaysCompleteAnimation, child: content);
      }
      if (config.dismissOn.contains(PopupDismiss.outsidePress)) {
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
    return Div(
      style: Style(pointerEvents: interactive ? .auto : .none),
      child: ExcludeFocus(
        excluding: !active || (!_open && _pointer?._holdingFocus != true),
        child: Div(
          key: panel.key,
          semantics: Semantics(exclude: !interactive),
          event: interactive ? _panelEvent(_pointerDismiss) : null,
          child: content,
        ),
      ),
    );
  }

  @override
  void dispose() {
    PassiveEscape.remove(this);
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
  Popup configuration;
  Offset? position;
  Rect? target;
  PopupGeometry? geometry;
  final AnimationController animation;
  Animation<double>? exitOpacity;
  final key = GlobalKey();
  Widget? content;

  void resolve(PopupGeometry next, MediaQueryData? media) {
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
    required this.atHeightLimit,
    required this.animation,
    required this.geometry,
    required this.position,
    required super.child,
  });

  final PopupGeometry? geometry;
  final bool atHeightLimit;
  final Offset? position;
  final PopupState state;
  final Animation<double> animation;
  @override
  bool updateShouldNotify(_PopupScope oldWidget) =>
      geometry != oldWidget.geometry || position != oldWidget.position || atHeightLimit != oldWidget.atHeightLimit;
}
