import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox, RendererBinding;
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
///       TouchAction(child: Div(event: Event(onTap: (_) => cancel()), child: '取消')),
///       TouchAction(child: Div(event: Event(onTap: (_) => confirm()), child: '确认')),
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
  });

  /// 包含可滑选操作的内容。
  final Widget child;

  /// 纵向滚动视口的状态键。内容可滚动时先长按，滑选中可触发边缘滚动。
  final GlobalKey<ScrollState>? scrollKey;

  /// 有效按下和移动时报告全局位置，松手或取消时报告 null。
  /// 仅供连续的视觉反馈使用，命令仍由松手时命中的 [TouchAction] 激活。
  final ValueChanged<Offset?>? onPositionChanged;

  /// 让鼠标主键也能拖过多个操作再松手。默认仍只响应触摸和手写笔。
  final bool allowMouseDrag;

  /// 当前节点是否处于触摸操作组内。
  static bool contains(BuildContext context) => _TouchActionRegion.of(context) != null;

  @override
  State<TouchActionScope> createState() => _TouchActionState();
}

/// 将一个可点击视图加入最近的触摸操作组，也支持透明包装。
class TouchAction extends SingleChildRenderObjectWidget {
  /// 滑入时使用子节点的 `style.onTap`，松手时调用该节点的 `event.onTap`。
  const TouchAction({super.key, required super.child, this.enabled = true});

  /// 此操作能否通过滑选激活。
  final bool enabled;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchAction(_TouchActionRegion.of(context), enabled);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    (renderObject as _RenderTouchAction)
      ..scope = _TouchActionRegion.of(context)
      ..enabled = enabled;
  }
}

class _RenderTouchAction extends RenderProxyBox {
  _RenderTouchAction(this.scope, this.enabled);

  _TouchActionState? scope;
  bool enabled;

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
  Ticker? _ticker;
  _RenderTouchAction? _origin;
  _RenderTouchAction? _target;
  _RenderTouchAction? _lastItem;
  PointerEvent? _pointer;
  bool _waitForHold = false;
  Duration _elapsed = Duration.zero;

  ScrollState? get _scrollPosition {
    final position = widget.scrollKey?.currentState;
    if (position == null) return null;
    return position.hasDimensions && position.maxScrollExtent > position.minScrollExtent ? position : null;
  }

  _RenderTouchAction? _hit(PointerEvent event) {
    // 每个位置重新命中，自动滚动后也能选到指针下新出现的条目。
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(result, event.position, event.viewId);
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
    final next = _hit(event);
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
      final next = _hit(event);
      if (next != null && !identical(next, _origin)) _claim(details);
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
    final selected = up == null ? null : _hit(up);
    _pointer = null;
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
