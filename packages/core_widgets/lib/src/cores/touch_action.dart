import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show MatrixUtils, PipelineOwner, RenderProxyBox, RendererBinding;
import 'package:flutter/scheduler.dart';

import '../../flutter_widgets.dart';
import '../foundation/haptics.dart';
import '../events/event.dart';
import 'div/event/index.dart';
import 'div/event/engin.dart' show EventInput;
import 'div/index.dart' show Div;
import 'div/element/element.dart' show DivElement, DivInput;
import 'scroll/scroll.dart' show ScrollState;

/// 让同一组操作支持按住滑选，松手时执行当前项。
/// ```dart
/// TouchActionScope(
///   child: Row(
///     children: [
///       TouchAction(child: Div(event: .new(onTap: (_) => cancel()), child: '取消')),
///       TouchAction(child: Div(event: .new(onTap: (_) => confirm()), child: '确认')),
///     ],
///   ),
/// );
/// ```
class TouchActionScope extends StatefulWidget {
  /// 为子树内显式加入的 [TouchAction] 启用滑选。
  const TouchActionScope({
    super.key,
    required this.child,
    this.scrollKey,
    this.onPositionChanged,
    this.allowMouseDrag = false,
    this.followAxis,
  });

  /// 包含可滑选操作的内容。
  final Widget child;

  /// 纵向滚动视口的状态键。内容可滚动时先长按，滑选中可触发边缘滚动。
  final GlobalKey<ScrollState>? scrollKey;

  /// 有效按下和移动时报告真实的全局位置（不裁剪或投影），松手或取消时报告 null。
  /// 只供连续的视觉反馈使用，不要在这里再次执行命令。
  final ValueChanged<Offset?>? onPositionChanged;

  /// 让鼠标主键也能拖过多个操作再松手。默认仍只响应触摸和手写笔。
  final bool allowMouseDrag;

  /// 指定单排操作的跟随轴。默认 null：只有指针实际命中同组可用项时才能激活。
  ///
  /// 例如水平标签栏设为 `.horizontal` 后，从任意可用项开始的滑选可以移到栏外，
  /// 保持按住时按横坐标跟随，超出首尾时停在边缘项，松手激活跟随到的项。
  /// 纵排对应 `.vertical`。间距取最近一项，禁用项、系统取消及从组外起手都不会激活。
  /// 仅影响本组当前指针，不安装全局事件监听，也不改变初次按下的命中范围。
  final Axis? followAxis;

  /// 当前节点是否处于触摸操作组内。
  static bool contains(BuildContext context) => _TouchActionRegion.of(context) != null;

  @override
  State<TouchActionScope> createState() => _TouchActionState();
}

/// 将一个可点击视图加入最近的触摸操作组，也支持透明包装。
class TouchAction extends SingleChildRenderObjectWidget {
  /// 滑入时使用子节点的 `style.onTap`，松手时调用该节点的 `event.onTap`。
  const TouchAction({super.key, required super.child, this.enabled = true, this.requireDirectHit = false});

  /// 此操作能否通过滑选激活。
  final bool enabled;

  /// 即使组允许越界跟随，此项也只能在指针实际命中时激活。
  /// 可用于同一排里的删除或更多菜单；移到它的投影范围不会误选相邻命令。
  final bool requireDirectHit;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTouchAction(_TouchActionRegion.of(context), enabled, requireDirectHit);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    (renderObject as _RenderTouchAction)
      ..scope = _TouchActionRegion.of(context)
      ..enabled = enabled
      ..requireDirectHit = requireDirectHit;
  }
}

class _RenderTouchAction extends RenderProxyBox {
  _RenderTouchAction(this._scope, this.enabled, this.requireDirectHit);

  // 只登记已挂载的命中节点。GlobalKey 重挂到另一组时不能保留旧组的候选项。
  _TouchActionState? _scope;
  _TouchActionState? get scope => _scope;
  set scope(_TouchActionState? next) {
    if (identical(next, _scope)) return;
    if (attached) _scope?._members.remove(this);
    _scope = next;
    if (attached) _scope?._members.add(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scope?._members.add(this);
  }

  @override
  void detach() {
    _scope?._members.remove(this);
    super.detach();
  }

  bool enabled;
  bool requireDirectHit;

  Rect _boundsIn(RenderBox root) => MatrixUtils.transformRect(getTransformTo(root), Offset.zero & size);

  // 每次命中时记录实际操作项，不依赖外层装饰的具体类型和层数。
  DivElement? _item;

  EventHandler<TapEventDetails>? get onTap {
    final item = _item;
    if (!enabled || item == null || !item.mounted || item.disabled) return null;
    return EventEngin.of(item.renderObject)?.event?.onTap;
  }

  void press(bool value) {
    if (attached && _item?.mounted == true) _item!.setPressed(value);
  }

  void activate(PointerUpEvent event) {
    final handler = onTap;
    if (!attached || handler == null) return;
    final renderDiv = _item!.renderObject;
    handler(
      TapEventDetails(
        originalEvent: event.original ?? event,
        globalPosition: event.position,
        localPosition: renderDiv.globalToLocal(event.position),
        buttons: kPrimaryButton,
        tapCount: 1,
      ),
    );
  }
}

class _TouchActionRegion extends InheritedWidget {
  const _TouchActionRegion({required this.owner, required super.child});

  final _TouchActionState owner;

  static _TouchActionState? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TouchActionRegion>()?.owner;

  @override
  bool updateShouldNotify(_TouchActionRegion oldWidget) => oldWidget.owner != owner;
}

class _TouchActionState extends State<TouchActionScope> with SingleTickerProviderStateMixin {
  final _haptics = TouchHaptics();
  final _members = <_RenderTouchAction>{};
  Ticker? _ticker;
  _RenderTouchAction? _origin;
  _RenderTouchAction? _target;
  _RenderTouchAction? _lastItem;
  PointerEvent? _pointer;
  Axis? _followAxis;
  Offset _start = Offset.zero;
  bool _waitForHold = false;
  Duration _elapsed = Duration.zero;

  ScrollState? get _scrollPosition {
    final position = widget.scrollKey?.currentState;
    if (position == null) return null;
    return position.hasDimensions && position.maxScrollExtent > position.minScrollExtent ? position : null;
  }

  _RenderTouchAction? _hit(PointerEvent event, {Offset? position}) {
    // 每个位置重新命中，自动滚动后也能选到指针下新出现的条目。
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(result, position ?? event.position, event.viewId);
    DivElement? item;
    for (final entry in result.path) {
      final target = entry.target;
      if (target is _RenderTouchAction) {
        if (!identical(target.scope, this)) return null;
        target._item = item;
        return target.onTap == null ? null : target;
      }
      // 命中顺序由内向外，保留最靠近 TouchAction 的可点击视图。
      final view = DivElement.from(target);
      if (view != null && EventEngin.of(view.renderObject)?.event?.onTap != null) item = view;
    }
    return null;
  }

  /// 起点通过真实命中验证后才允许轴向投影。按实际可见边界选最近一项，不能按等宽下标估算：
  /// 行内可能有留白、非等宽项、变换或 RTL。禁用项仍占位，不能穿过它激活旁边的命令。
  _RenderTouchAction? _resolve(PointerEvent event) {
    final axis = _followAxis;
    if (axis == null) return _hit(event);
    final root = context.findRenderObject();
    if (root is! RenderBox || !root.attached || !root.hasSize || root.size.isEmpty) return null;
    final bounds = Offset.zero & root.size;
    final local = root.globalToLocal(event.position);
    final x = axis == .horizontal ? local.dx : local.dy;
    // 连续事件通常还在原项的投影内。先走一次局部坐标转换，不必逐个测量整排。
    final current = _target;
    if (event is PointerMoveEvent &&
        current != null &&
        current.scope == this &&
        !current.requireDirectHit &&
        current.attached &&
        current.hasSize &&
        current.onTap != null) {
      final rect = current._boundsIn(root).intersect(bounds);
      if (!rect.isEmpty &&
          (axis == .horizontal ? x >= rect.left && x < rect.right : x >= rect.top && x < rect.bottom)) {
        return current;
      }
    }
    _RenderTouchAction? nearest;
    Rect? area;
    var distance = double.infinity;
    for (final member in _members) {
      if (!member.hasSize || member.size.isEmpty) continue;
      final rect = member._boundsIn(root).intersect(bounds);
      if (rect.isEmpty) continue;
      final start = axis == .horizontal ? rect.left : rect.top;
      final end = axis == .horizontal ? rect.right : rect.bottom;
      final inside = x >= start && x < end;
      final gap = inside ? 0.0 : (x < start ? start - x : x - end);
      if (!inside && (gap > distance || gap == distance && member != _target)) continue;
      nearest = member;
      area = rect;
      distance = gap;
      if (inside) break;
    }
    if (nearest == null || !nearest.enabled) return null;
    if (nearest.requireDirectHit) return identical(_hit(event), nearest) ? nearest : null;
    // 间距和首尾外侧也复用原目标。跨项及松手仍验证遮挡、卸载和最新的可点击节点。
    if (event is PointerMoveEvent && nearest == _target && nearest.onTap != null) return nearest;
    final hit = _hit(event, position: root.localToGlobal(area!.center));
    return identical(hit, nearest) ? hit : null;
  }

  /// 只跟踪从有效项开始的第一根触点，轻点仍由原按钮处理。
  void _down(PointerEventDetails details) {
    final event = details.pointerEvent;
    if (_pointer != null ||
        details.defaultPrevented ||
        event.buttons != kPrimaryButton ||
        !(TouchHaptics.accepts(event) || widget.allowMouseDrag && event.kind == .mouse)) {
      return;
    }
    _origin = _hit(event);
    if (_origin == null) return;
    _followAxis = widget.followAxis;
    _start = event.position;
    _pointer = event;
    _waitForHold = _scrollPosition != null;
    widget.onPositionChanged?.call(event.position);
    // 可滚动时先由视口区分轻点与起滑，长按接管后才由滑选组直接切换样式。
    if (!_waitForHold) {
      final item = _origin?._item;
      if (item != null) EventInput.trackTouchPress(details, item.renderObject);
    }
  }

  /// 滚动先于长按认领时会收到原始取消；无效起点、其他触点不能触发默认长按独占。
  void _longPress(LongPressEventDetails details) {
    if (details.defaultPrevented) return;
    details.preventDefault();
    if (_waitForHold && _pointer?.pointer == details.pointer) _claim(details);
  }

  /// 先独占当前路线并取消原按钮的点击，才允许滑选接管松手激活。
  void _claim(GestureDetails details) {
    final origin = _origin;
    final event = _pointer;
    if (event == null || origin == null || !origin.attached || origin.onTap == null || origin.scope != this) return;
    if (!details.eagerGesture(cancelSelfTap: true) || !mounted || !identical(_pointer, event)) return;
    details.stopPropagation();
    _haptics.reset();
    _lastItem = origin;
    _origin = null;
    _updateTarget(event);
  }

  void _updateTarget(PointerEvent event) {
    final next = _resolve(event);
    if (identical(next, _target)) return;
    _target?.press(false);
    _target = next;
    if (next == null) return;
    next.press(true);
    if (!identical(next, _lastItem) && TouchHaptics.accepts(event)) _haptics.selection();
    _lastItem = next;
  }

  void _move(PointerEventDetails details) {
    if (details.pointer != _pointer?.pointer) return;
    final event = details.pointerEvent;
    _pointer = event;
    widget.onPositionChanged?.call(event.position);
    if (_origin != null) {
      if (_waitForHold || details.defaultPrevented) return;
      // 从原项直接垂直移出也要接管；轻点仍交给按钮，不重复激活。
      final moved = _followAxis != null && (event.position - _start).distanceSquared > kTouchSlop * kTouchSlop;
      if (moved) {
        _claim(details);
      } else {
        final next = _hit(event);
        if ((next != null || _followAxis != null) && !identical(next, _origin)) _claim(details);
      }
      return;
    }
    _updateTarget(event);
    final position = _scrollPosition;
    if (position == null || !_canScroll(position, _edgeSpeed(event.position))) {
      _ticker?.stop();
    } else if (_ticker?.isActive != true) {
      _elapsed = Duration.zero;
      (_ticker ??= createTicker(_scroll)).start();
    }
  }

  double _edgeSpeed(Offset global) {
    final render = context.findRenderObject();
    if (render is! RenderBox || !render.hasSize) return 0;
    final local = render.globalToLocal(global);
    if (!(Offset.zero & render.size).contains(local)) return 0;
    final edge = math.min(32.0, render.size.height / 3);
    if (local.dy < edge) return -360 * (1 - local.dy / edge);
    final bottom = render.size.height - local.dy;
    return bottom < edge ? 360 * (1 - bottom / edge) : 0;
  }

  static bool _canScroll(ScrollState position, double speed) =>
      speed < 0 && position.offset > position.minScrollExtent ||
      speed > 0 && position.offset < position.maxScrollExtent;

  void _scroll(Duration elapsed) {
    final position = _scrollPosition;
    final pointer = _pointer;
    if (position == null || pointer == null) {
      _ticker?.stop();
      return;
    }
    final speed = _edgeSpeed(pointer.position);
    if (!_canScroll(position, speed)) {
      _ticker?.stop();
      return;
    }
    final delta = math.min(.05, (elapsed - _elapsed).inMicroseconds / Duration.microsecondsPerSecond);
    _elapsed = elapsed;
    if (delta == 0) return;
    position.jumpTo((position.offset + speed * delta).clamp(position.minScrollExtent, position.maxScrollExtent));
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_pointer, pointer)) _updateTarget(pointer);
    });
  }

  void _finish(PointerEvent event) {
    if (event.pointer != _pointer?.pointer) return;
    final up = _origin == null && event is PointerUpEvent ? event : null;
    final selected = up == null ? null : _resolve(up);
    _pointer = null;
    _followAxis = null;
    _origin = null;
    _lastItem = null;
    _ticker?.stop();
    _target?.press(false);
    _target = null;
    widget.onPositionChanged?.call(null);
    if (up != null) selected?.activate(up);
  }

  @override
  void dispose() {
    _pointer = null;
    _target?.press(false);
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _TouchActionRegion(
    owner: this,
    child: Div(
      event: Event(
        behavior: .deferToChild,
        config: const .new(
          longPressDelay: kLongPressTimeout,
          longPressDevices: {.touch, .stylus},
          longPressCancelDistance: kTouchSlop,
        ),
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: (e) => _finish(e.pointerEvent),
        onPointerCancel: _finish,
        onLongPress: widget.scrollKey == null ? null : _longPress,
      ),
      child: widget.child,
    ),
  );
}
