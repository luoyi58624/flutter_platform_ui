part of 'workload.dart';

/// 两侧只执行相同的轻量业务回调；每条轨迹独立核对，不能用漏发换取更低的用时。
class EventCalls {
  var starts = 0, updates = 0, ends = 0, taps = 0, special = 0, replies = 0;
  var dx = 0.0, dy = 0.0, scale = 0.0;
  var angle = 0.0, angleSum = 0.0;

  void start(Object _) => starts++;
  void end(Object _) => ends++;
  void tap() => taps++;
  void other() => special++;

  void move(Offset delta) {
    updates++;
    dx += delta.dx;
    dy += delta.dy;
  }

  void translate(Offset delta) {
    if (delta != const Offset(1, 0)) throw StateError('双指平移焦点位移错误：$delta');
    move(delta);
  }

  void cancelTap() {
    if (starts != 1 || special != 0) throw StateError('点击取消次序错误');
    other();
  }

  void zoom(double value) {
    updates++;
    scale = value;
  }

  void rotate(double radians, double factor) {
    updates++;
    angle = radians;
    angleSum += radians;
    scale = factor;
  }

  void reply({required bool allowPlatformDefault}) => replies += allowPlatformDefault ? 1 : -1;

  Widget flutter(EventScene scene, Widget? child, {required bool listener}) => switch (scene) {
    .hover when listener => native.Listener(behavior: .opaque, onPointerHover: (e) => move(e.delta)),
    _ when listener && scene != .panZoom && !scene.wheelInput => native.Listener(
      behavior: .opaque,
      onPointerDown: start,
      onPointerMove: (e) => move(e.delta),
      onPointerUp: end,
      onPointerCancel: (_) => other(),
      child: child,
    ),
    .tap || .mouseTap => native.GestureDetector(behavior: .opaque, onTap: tap),
    .tap10 => native.GestureDetector(behavior: .opaque, onTap: child == null ? tap : other, child: child),
    .tapExit => native.GestureDetector(behavior: .opaque, onTapDown: start, onTapCancel: cancelTap, onTap: tap),
    .tapPhases => native.GestureDetector(behavior: .opaque, onTapDown: start, onTapUp: end, onTap: tap),
    .secondary => native.GestureDetector(behavior: .opaque, onSecondaryTap: tap),
    .doubleTap => native.GestureDetector(behavior: .opaque, onTap: tap, onDoubleTap: other),
    .longPress => native.GestureDetector(behavior: .opaque, onTap: tap, onLongPress: other),
    .cancel => native.Listener(behavior: .opaque, onPointerDown: start, onPointerCancel: end),
    .raw || .raw10 || .raw100 || .rawLeaf10 || .rawLeaf100 => native.Listener(
      behavior: .opaque,
      onPointerDown: start,
      onPointerMove: (e) => move(e.delta),
      onPointerUp: end,
      child: child,
    ),
    .horizontal || .horizontalCancel => native.GestureDetector(
      behavior: .opaque,
      onHorizontalDragStart: start,
      onHorizontalDragUpdate: (e) => move(e.delta),
      onHorizontalDragEnd: end,
      onHorizontalDragCancel: scene.dragCancel ? other : null,
    ),
    .vertical || .tapDrag || .verticalCancel => native.GestureDetector(
      behavior: .opaque,
      onTap: scene == .tapDrag ? tap : null,
      onVerticalDragStart: start,
      onVerticalDragUpdate: (e) => move(e.delta),
      onVerticalDragEnd: end,
      onVerticalDragCancel: scene.dragCancel ? other : null,
    ),
    .pan || .panCancel => native.GestureDetector(
      behavior: .opaque,
      onPanStart: start,
      onPanUpdate: (e) => move(e.delta),
      onPanEnd: end,
      onPanCancel: scene.dragCancel ? other : null,
    ),
    .twoPan => native.GestureDetector(
      behavior: .opaque,
      onScaleStart: start,
      onScaleUpdate: (e) {
        // 官方在确认 Scale 时先发一次起手更新，不计入稳定的 64 个焦点位移。
        if (updates == 0) {
          updates++;
          return;
        }
        translate(e.focalPointDelta);
      },
      onScaleEnd: end,
    ),
    .pinch => native.GestureDetector(
      behavior: .opaque,
      onScaleStart: start,
      onScaleUpdate: (e) => zoom(e.scale),
      onScaleEnd: end,
    ),
    .rotation => native.GestureDetector(
      behavior: .opaque,
      onScaleStart: start,
      onScaleUpdate: (e) => rotate(e.rotation, e.scale),
      onScaleEnd: end,
    ),
    .panZoom => native.Listener(
      behavior: .opaque,
      onPointerPanZoomStart: start,
      onPointerPanZoomUpdate: (e) {
        move(e.panDelta);
        scale = e.scale;
      },
      onPointerPanZoomEnd: end,
    ),
    .hover => native.MouseRegion(onEnter: start, onHover: (e) => move(e.delta), onExit: end),
    .wheelConsumed => native.Listener(
      behavior: .opaque,
      onPointerSignal: (e) {
        GestureBinding.instance.pointerSignalResolver.register(e, (event) {
          move((event as PointerScrollEvent).scrollDelta);
          event.respond(allowPlatformDefault: false);
        });
      },
    ),
    .wheel => native.Listener(behavior: .opaque, onPointerSignal: (e) => move((e as PointerScrollEvent).scrollDelta)),
  };

  Event div(EventScene scene, {required bool listener, required bool leaf}) => switch (scene) {
    .hover when listener => Event(onPointerHover: (e) => move(e.delta)),
    _ when listener && scene != .panZoom && !scene.wheelInput => Event(
      onPointerDown: start,
      onPointerMove: (e) => move(e.delta),
      onPointerUp: end,
      onPointerCancel: (_) => other(),
    ),
    .tap || .mouseTap => Event(onTap: (_) => tap()),
    .tap10 => Event(
      onTap: leaf
          ? (e) {
              e.stopPropagation();
              tap();
            }
          : (_) => other(),
    ),
    .tapExit => Event(
      config: const EventConfig(tapCancelDistance: kTouchSlop),
      onTapDown: start,
      onTapCancel: (_) => cancelTap(),
      onTap: (_) => tap(),
    ),
    .tapPhases => Event(onTapDown: start, onTapUp: end, onTap: (_) => tap()),
    .secondary => Event(onSecondaryTap: (_) => tap()),
    .doubleTap => Event(onTap: (_) => tap(), onDoubleTap: (_) => other()),
    .longPress => Event(onTap: (_) => tap(), onLongPress: (_) => other()),
    .cancel => Event(onPointerDown: start, onPointerCancel: end),
    .raw ||
    .raw10 ||
    .raw100 ||
    .rawLeaf10 ||
    .rawLeaf100 => Event(onPointerDown: start, onPointerMove: (e) => move(e.delta), onPointerUp: end),
    .horizontal || .horizontalCancel => Event(
      onHorizontalDragStart: start,
      onHorizontalDragUpdate: (e) => move(e.delta),
      onHorizontalDragEnd: end,
      onHorizontalDragCancel: scene.dragCancel ? (_) => other() : null,
    ),
    .vertical || .tapDrag || .verticalCancel => Event(
      config: scene == .tapDrag ? const EventConfig(tapCancelDistance: kTouchSlop) : null,
      onTap: scene == .tapDrag ? (_) => tap() : null,
      onVerticalDragStart: start,
      onVerticalDragUpdate: (e) => move(e.delta),
      onVerticalDragEnd: end,
      onVerticalDragCancel: scene.dragCancel ? (_) => other() : null,
    ),
    .pan || .panCancel => Event(
      onDragStart: start,
      onDragUpdate: (e) => move(e.delta),
      onDragEnd: end,
      onDragCancel: scene.dragCancel ? (_) => other() : null,
    ),
    .twoPan => Event(onScaleStart: start, onScaleUpdate: (e) => translate(e.delta), onScaleEnd: end),
    .pinch => Event(onScaleStart: start, onScaleUpdate: (e) => zoom(e.scale), onScaleEnd: end),
    .rotation => Event(onScaleStart: start, onRotationUpdate: (e) => rotate(e.rotation, e.scale), onScaleEnd: end),
    .panZoom => Event(
      onPointerPanZoomStart: start,
      onPointerPanZoomUpdate: (e) {
        move(e.delta);
        scale = e.scale;
      },
      onPointerPanZoomEnd: end,
    ),
    .hover => Event(onPointerEnter: start, onPointerHover: (e) => move(e.delta), onPointerExit: end),
    .wheelConsumed => Event(onPointerSignal: (e) => move(e.consumeAllDelta())),
    .wheel => Event(onPointerSignal: (e) => move((e.originalEvent as PointerScrollEvent).scrollDelta)),
  };

  /// 在 AOT 也逐条验证，不依赖 test runner 或仅 Debug 生效的 assert。
  static void _check(Object actual, Object expected, {required String reason}) {
    if (actual != expected) throw StateError('$reason: $actual != $expected');
  }

  static void _near(double actual, double expected, String reason) {
    if (!actual.isFinite || (actual - expected).abs() > 1e-6) {
      throw StateError('$reason: $actual != $expected (±1e-6)');
    }
  }

  void verifyAndReset(EventScene scene, bool div, EventTrace? raw) {
    final label = '${scene.name}/${div ? "Div" : "Flutter"}';
    if (raw != null && scene != .panZoom && !scene.wheelInput) {
      // Listener 只观察物理输入，首个越阈 Move、第二指、取消都必须原样送达。
      final events = [...raw.start, ?raw.afterGap, ?raw.secondDown, ...raw.updates, ...raw.end];
      final count = scene.listeners;
      // 离开命中区域的最后一笔 hover 不会送到盒子。
      final Iterable<PointerEvent> moves = scene == .hover
          ? [raw.start.single, ...raw.updates]
          : events.whereType<PointerMoveEvent>();
      final sum = moves.fold(Offset.zero, (total, e) => total + e.delta);
      _check(
        (starts, updates, ends, special),
        (
          events.whereType<PointerDownEvent>().length * count,
          moves.length * count,
          events.whereType<PointerUpEvent>().length * count,
          events.whereType<PointerCancelEvent>().length * count,
        ),
        reason: label,
      );
      _check((dx, dy, taps, replies), (sum.dx * count, sum.dy * count, 0, 0), reason: label);
    } else {
      _verifyGesture(scene, div, label);
    }
    starts = updates = ends = taps = special = replies = 0;
    dx = dy = scale = angle = angleSum = 0;
  }

  void _verifyGesture(EventScene scene, bool div, String label) {
    const n = EventTrace.moves;
    const distance = n * 2.0;
    final expected = switch (scene) {
      .tapExit => (1, 0, 0, 0, 1, 0),
      .tap || .tap10 || .mouseTap || .secondary => (0, 0, 0, 1, 0, 0),
      .tapPhases => (1, 0, 1, 1, 0, 0),
      .doubleTap || .longPress => (0, 0, 0, 0, 1, 0),
      .cancel => (1, 0, 1, 0, 0, 0),
      .raw ||
      .raw10 ||
      .raw100 ||
      .rawLeaf10 ||
      .rawLeaf100 => (scene.listeners, n * scene.listeners, scene.listeners, 0, 0, 0),
      .horizontal || .vertical || .tapDrag || .pan || .panZoom => (1, n, 1, 0, 0, 0),
      // Flutter 在拖动已接受后收到 PointerCancel 会发 End；引擎则发 Cancel，不能按同一终态计胜。
      .horizontalCancel || .verticalCancel || .panCancel => (1, n, div ? 0 : 1, 0, div ? 1 : 0, 0),
      // Flutter 起手帧多一次 ScaleUpdate；只对比越阈值后的 n 次稳态更新。
      .pinch || .rotation || .twoPan => (1, div ? n : n + 1, 1, 0, 0, 0),
      .hover => (1, n + 1, 1, 0, 0, 0),
      .wheel || .wheelConsumed => (0, n, 0, 0, 0, scene == .wheel ? n : -n),
    };
    _check((starts, updates, ends, taps, special, replies), expected, reason: label);
    final delta = switch (scene) {
      .raw || .raw10 || .raw100 || .rawLeaf10 || .rawLeaf100 => (distance * scene.listeners, 0.0),
      .horizontal || .horizontalCancel || .panZoom => (distance, 0.0),
      .pan || .panCancel => (distance, distance),
      .vertical || .verticalCancel || .tapDrag => (0.0, distance),
      .hover => (110 + distance, 110.0),
      .twoPan => (n * 1.0, 0.0),
      .wheel || .wheelConsumed => (0.0, n * 20.0),
      _ => (0.0, 0.0),
    };
    _check((dx, dy), delta, reason: label);
    if (scene == .pinch) _near(scale, (140 + distance) / 140, label);
    if (scene == .rotation) {
      _near(scale, 1, label);
      _near(angle, EventTrace.turn, label);
      _near(angleSum, EventTrace.turn * (n + 1) / 2, label);
    }
    if (scene == .panZoom) _check(scale, 2, reason: label);
  }
}
