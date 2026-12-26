part of 'dispatch_test.dart';

/// 两侧只执行相同的轻量业务回调；每条轨迹独立核对，不能用漏发换取更低的用时。
class _Calls {
  var starts = 0, updates = 0, ends = 0, taps = 0, special = 0, replies = 0;
  var dx = 0.0, dy = 0.0, scale = 0.0;

  void start(Object _) => starts++;
  void end(Object _) => ends++;
  void tap() => taps++;
  void other() => special++;

  void move(Offset delta) {
    updates++;
    dx += delta.dx;
    dy += delta.dy;
  }

  void zoom(double value) {
    updates++;
    scale = value;
  }

  void reply({required bool allowPlatformDefault}) => replies += allowPlatformDefault ? 1 : -1;

  Widget flutter(_Case scene, Widget? child) => switch (scene) {
    .tap || .mouseTap => native.GestureDetector(behavior: .opaque, onTap: tap),
    .tapPhases => native.GestureDetector(behavior: .opaque, onTapDown: start, onTapUp: end, onTap: tap),
    .secondary => native.GestureDetector(behavior: .opaque, onSecondaryTap: tap),
    .doubleTap => native.GestureDetector(behavior: .opaque, onTap: tap, onDoubleTap: other),
    .longPress => native.GestureDetector(behavior: .opaque, onTap: tap, onLongPress: other),
    .cancel => native.Listener(behavior: .opaque, onPointerDown: start, onPointerCancel: end),
    .raw || .raw10 => native.Listener(
      behavior: .opaque,
      onPointerDown: start,
      onPointerMove: (e) => move(e.delta),
      onPointerUp: end,
      child: child,
    ),
    .horizontal => native.GestureDetector(
      behavior: .opaque,
      onHorizontalDragStart: start,
      onHorizontalDragUpdate: (e) => move(e.delta),
      onHorizontalDragEnd: end,
    ),
    .vertical || .tapDrag => native.GestureDetector(
      behavior: .opaque,
      onTap: scene == .tapDrag ? tap : null,
      onVerticalDragStart: start,
      onVerticalDragUpdate: (e) => move(e.delta),
      onVerticalDragEnd: end,
    ),
    .pan => native.GestureDetector(
      behavior: .opaque,
      onPanStart: start,
      onPanUpdate: (e) => move(e.delta),
      onPanEnd: end,
    ),
    .pinch => native.GestureDetector(
      behavior: .opaque,
      onScaleStart: start,
      onScaleUpdate: (e) => zoom(e.scale),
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
    .wheel => native.Listener(behavior: .opaque, onPointerSignal: (e) => move((e as PointerScrollEvent).scrollDelta)),
  };

  Event div(_Case scene) => switch (scene) {
    .tap || .mouseTap => Event(onTap: (_) => tap()),
    .tapPhases => Event(onTapDown: start, onTapUp: end, onTap: (_) => tap()),
    .secondary => Event(onSecondaryTap: (_) => tap()),
    .doubleTap => Event(onTap: (_) => tap(), onDoubleTap: (_) => other()),
    .longPress => Event(onTap: (_) => tap(), onLongPress: (_) => other()),
    .cancel => Event(onPointerDown: start, onPointerCancel: end),
    .raw || .raw10 => Event(onPointerDown: start, onPointerMove: (e) => move(e.delta), onPointerUp: end),
    .horizontal => Event(
      onHorizontalDragStart: start,
      onHorizontalDragUpdate: (e) => move(e.delta),
      onHorizontalDragEnd: end,
    ),
    .vertical || .tapDrag => Event(
      config: scene == .tapDrag ? const EventConfig(tapCancelDistance: kTouchSlop) : null,
      onTap: scene == .tapDrag ? (_) => tap() : null,
      onVerticalDragStart: start,
      onVerticalDragUpdate: (e) => move(e.delta),
      onVerticalDragEnd: end,
    ),
    .pan => Event(onDragStart: start, onDragUpdate: (e) => move(e.delta), onDragEnd: end),
    .pinch => Event(onScaleStart: start, onScaleUpdate: (e) => zoom(e.scale), onScaleEnd: end),
    .panZoom => Event(
      onPointerPanZoomStart: start,
      onPointerPanZoomUpdate: (e) {
        move(e.delta);
        scale = e.scale;
      },
      onPointerPanZoomEnd: end,
    ),
    .hover => Event(onPointerEnter: start, onPointerHover: (e) => move(e.delta), onPointerExit: end),
    .wheel => Event(onPointerSignal: (e) => move((e.originalEvent as PointerScrollEvent).scrollDelta)),
  };

  void verifyAndReset(_Case scene, bool div) {
    const n = _Trace.moves;
    const distance = n * 2.0;
    final expected = switch (scene) {
      .tap || .mouseTap || .secondary => (0, 0, 0, 1, 0, 0),
      .tapPhases => (1, 0, 1, 1, 0, 0),
      .doubleTap || .longPress => (0, 0, 0, 0, 1, 0),
      .cancel => (1, 0, 1, 0, 0, 0),
      .raw ||
      .raw10 ||
      .horizontal ||
      .vertical ||
      .tapDrag ||
      .pan ||
      .panZoom => (scene.depth, n * scene.depth, scene.depth, 0, 0, 0),
      // Flutter 起手帧多一次 ScaleUpdate；只对比越阈值后的 n 次稳态更新。
      .pinch => (1, div ? n : n + 1, 1, 0, 0, 0),
      .hover => (1, n + 1, 1, 0, 0, 0),
      .wheel => (0, n, 0, 0, 0, n),
    };
    final label = '${scene.name}/${div ? "Div" : "Flutter"}';
    expect((starts, updates, ends, taps, special, replies), expected, reason: label);
    final delta = switch (scene) {
      .raw || .raw10 || .horizontal || .panZoom => (distance * scene.depth, 0.0),
      .pan => (distance, distance),
      .vertical || .tapDrag => (0.0, distance),
      .hover => (110 + distance, 110.0),
      .wheel => (0.0, n * 20.0),
      _ => (0.0, 0.0),
    };
    expect((dx, dy), delta, reason: label);
    if (scene == .pinch) expect(scale, closeTo((140 + distance) / 140, 1e-6), reason: label);
    if (scene == .panZoom) expect(scale, 2, reason: label);
    starts = updates = ends = taps = special = replies = 0;
    dx = dy = scale = 0;
  }
}
