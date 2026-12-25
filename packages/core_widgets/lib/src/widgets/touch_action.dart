import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox, RendererBinding;
import 'package:flutter/scheduler.dart';

import '../../flutter_widgets.dart';
import '../foundation/haptics.dart';
import '../cores/div/event/event.dart';
import '../cores/div/index.dart' show Div;
import '../cores/div/render/div.dart';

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
  const TouchActionScope({super.key, required this.child, this.scrollController});

  /// 包含可滑选操作的内容。
  final Widget child;

  /// 纵向滚动视口的控制器。内容可滚动时先长按，滑选中可触发边缘滚动。
  final ScrollController? scrollController;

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

  // 读取实际宿主而不是构造时的配置，保留波纹等包装附加的事件。
  RenderDiv? get _renderDiv {
    RenderBox? node = child;
    while (node is RenderProxyBox && node is! RenderDiv) {
      node = node.child;
    }
    return node is RenderDiv ? node : null;
  }

  EventHandler<TapEventDetails>? get onTap {
    final renderDiv = _renderDiv;
    return !enabled || renderDiv == null || renderDiv.disabled ? null : renderDiv.event?.onTap;
  }

  void press(bool value) {
    final renderDiv = _renderDiv;
    if (attached && renderDiv != null) renderDiv.setTap(value);
  }

  void activate(PointerUpEvent event) {
    final renderDiv = _renderDiv;
    if (!attached || renderDiv == null) return;
    onTap?.call(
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
  late final _gesture = _TouchActionGesture(this);
  Ticker? _ticker;
  _RenderTouchAction? _target;
  _RenderTouchAction? _lastItem;
  PointerEvent? _pointer;
  Duration _elapsed = Duration.zero;

  ScrollPosition? get _scrollPosition {
    final controller = widget.scrollController;
    if (controller == null || controller.positions.length != 1) return null;
    final position = controller.position;
    return position.hasContentDimensions && position.maxScrollExtent > position.minScrollExtent ? position : null;
  }

  _RenderTouchAction? hit(PointerEvent event) {
    // 每个位置重新命中，自动滚动后也能选到指针下新出现的条目。
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(result, event.position, event.viewId);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is _RenderTouchAction) {
        return identical(target.scope, this) && target.onTap != null ? target : null;
      }
    }
    return null;
  }

  void begin(_RenderTouchAction origin, PointerEvent event) {
    _haptics.reset();
    _lastItem = origin;
    _pointer = event;
    _updateTarget(event);
  }

  void _updateTarget(PointerEvent event) {
    final next = hit(event);
    if (identical(next, _target)) return;
    _target?.press(false);
    _target = next;
    if (next == null) return;
    next.press(true);
    if (!identical(next, _lastItem)) _haptics.selection();
    _lastItem = next;
  }

  void move(PointerEvent event) {
    _pointer = event;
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

  static bool _canScroll(ScrollPosition position, double speed) =>
      speed < 0 && position.pixels > position.minScrollExtent ||
      speed > 0 && position.pixels < position.maxScrollExtent;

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
    position.jumpTo((position.pixels + speed * delta).clamp(position.minScrollExtent, position.maxScrollExtent));
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final current = _pointer;
      if (mounted && current != null) _updateTarget(current);
    });
  }

  void end(PointerUpEvent? up) {
    final selected = up == null ? null : hit(up);
    _pointer = null;
    _lastItem = null;
    _ticker?.stop();
    _target?.press(false);
    _target = null;
    if (up != null) selected?.activate(up);
  }

  @override
  void dispose() {
    _gesture.dispose();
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
        onPointerDown: (e) => _gesture.addPointer(e.pointerEvent as PointerDownEvent),
      ),
      child: widget.child,
    ),
  );
}

class _TouchActionGesture extends OneSequenceGestureRecognizer {
  _TouchActionGesture(this.scope)
    : super(
        supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus},
        allowedButtonsFilter: (buttons) => buttons == kPrimaryButton,
      );

  final _TouchActionState scope;
  PointerDownEvent? _down;
  PointerEvent? _latest;
  _RenderTouchAction? _origin;
  Timer? _hold;
  bool _requested = false;
  bool _accepted = false;

  bool get _active => _requested && _accepted;

  @override
  String get debugDescription => '触摸滑选';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_down != null) return;
    final origin = scope.hit(event);
    if (origin == null) return;
    _down = event;
    _latest = event;
    _origin = origin;
    super.addAllowedPointer(event);
    // 可滚动时先给普通拖动机会，长按超时后才认领手势。
    if (scope._scrollPosition != null) _hold = Timer(kLongPressTimeout, _request);
  }

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {}

  @override
  void handleEvent(PointerEvent event) {
    final down = _down;
    if (down == null || event.pointer != down.pointer) return;
    _latest = event;
    if (event is PointerMoveEvent) {
      if (_active) {
        scope.move(event);
      } else if (_hold != null) {
        if ((event.position - down.position).distance > computeHitSlop(event.kind, gestureSettings)) _finish();
      } else if (!_requested) {
        final next = scope.hit(event);
        if (next != null && !identical(next, _origin)) _request();
      }
    } else if (event is PointerUpEvent) {
      _finish(event);
    } else if (event is PointerCancelEvent || event is PointerRemovedEvent) {
      _finish();
    }
  }

  void _request() {
    final down = _down;
    if (down == null) return;
    _hold?.cancel();
    _hold = null;
    _requested = true;
    if (_accepted) {
      scope.begin(_origin!, _latest!);
    } else {
      resolvePointer(down.pointer, GestureDisposition.accepted);
    }
  }

  @override
  void acceptGesture(int pointer) {
    if (pointer != _down?.pointer) return;
    _accepted = true;
    if (_requested) scope.begin(_origin!, _latest!);
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _down?.pointer) _finish();
  }

  void _finish([PointerUpEvent? up]) {
    final pointer = _down?.pointer;
    if (pointer == null) return;
    final active = _active;
    _down = null;
    _latest = null;
    _origin = null;
    _hold?.cancel();
    _hold = null;
    _requested = false;
    _accepted = false;
    // 没有滑选的普通点击继续由原来的按钮手势处理。
    resolvePointer(pointer, GestureDisposition.rejected);
    stopTrackingPointer(pointer);
    if (active) scope.end(up);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _finish();
    super.dispose();
  }
}
