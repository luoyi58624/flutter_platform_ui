// 回归：滚动同步路径（auto-scroll tick / 滚动 offset 变化）的 handle 端点重解析
// 必须走与 move 路径同口径的 H1 touch-through 修正——手指按在行下方手柄上，
// raw 位置直接命中会落到低约一行处，边缘自动滚动期间端点在两行间逐帧跳变。
import 'package:base_ui/src/cores/selection/core/core.dart';

import 'package:flutter/gestures.dart' show GestureBinding, PointerCancelEvent, PointerMoveEvent, PointerUpEvent;
import 'package:flutter_test/flutter_test.dart';

/// 记录端点查询点的假 host；anchor 可配以驱动 H1 grab 偏移。

class _RecordingHost implements SelectionMagnifierHost {
  final List<Offset> endpointQueries = <Offset>[];

  ({Offset globalBottom, double lineHeight})? anchor;

  @override
  ({bool changed, SelectionHandleSide side}) setSelectionHandleEndpoint(
    SelectionHandleSide side,
    Offset globalPosition,
  ) {
    endpointQueries.add(globalPosition);
    return (changed: false, side: side);
  }

  @override
  ({Offset globalBottom, double lineHeight})? handleAnchorFor(SelectionHandleSide side) => anchor;

  @override
  Object? captureHandleEndpointPosition(SelectionHandleSide side) => 0;

  @override
  bool get handleHapticsEnabled => false;

  @override
  void onDragInfoChanged() {}

  @override
  void syncDragScrollViewportsForHandleDrag() {}

  @override
  void updateAutoScrollForHandleDrag(Offset globalPosition) {}

  @override
  void stopAutoScrollAndClearViewports() {}

  @override
  void flushDeferredSelectionInfo() {}

  @override
  void startGlobalPointerRoute() {}

  @override
  void stopGlobalPointerRoute() {}
}

class _PositionHost extends _RecordingHost {
  ({String member, int offset}) current = (member: 'first', offset: 5);

  @override
  Object? captureHandleEndpointPosition(SelectionHandleSide side) => current;

  @override
  ({bool changed, SelectionHandleSide side}) setSelectionHandleEndpoint(
    SelectionHandleSide side,
    Offset globalPosition,
  ) {
    current = (member: 'second', offset: 8);
    return (changed: true, side: side);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('句柄停顿后跨成员拖动，松手仍保留最后命中的成员和偏移', () {
    var micros = 0;
    final host = _PositionHost();
    final controller = SelectionMagnifierHandleController(host, nowMicros: () => micros);
    controller.begin(.end, Offset.zero);
    micros = 400000;
    controller.update(const Offset(20, 20));
    expect(host.current, (member: 'second', offset: 8));
    micros = 450000;
    controller.end();
    expect(host.current, (member: 'second', offset: 8));
  });

  test('抬起时提交合帧内的最后一次移动，忽略抬起坐标的漂移', () {
    var micros = 0;
    const pointer = 42;
    final host = _RecordingHost();
    final controller = SelectionMagnifierHandleController(host, nowMicros: () => micros);
    addTearDown(controller.detach);
    controller.begin(.end, Offset.zero, pointer: pointer);
    final router = GestureBinding.instance.pointerRouter;
    const first = Offset(20, 0);
    const last = Offset(35, 0);

    router.route(const PointerMoveEvent(pointer: pointer, position: first));
    micros = 2000;
    router.route(const PointerMoveEvent(pointer: pointer, position: last));
    expect(host.endpointQueries, [first], reason: '第二次移动等待合帧');

    micros = 3000;
    router.route(const PointerUpEvent(pointer: pointer, position: Offset(38, 1)));
    expect(host.endpointQueries, [first, last]);
    expect(controller.isHandleDragInProgress, isFalse);
  });

  test('取消句柄保留最后有效位置并解除指针路由', () {
    const pointer = 43;
    const last = Offset(20, 20);
    final host = _RecordingHost();
    final controller = SelectionMagnifierHandleController(host);
    addTearDown(controller.detach);
    controller.begin(.end, Offset.zero, pointer: pointer);
    final router = GestureBinding.instance.pointerRouter;

    router.route(const PointerMoveEvent(pointer: pointer, position: last));
    router.route(const PointerCancelEvent(pointer: pointer, position: Offset(30, 30)));
    expect(controller.isHandleDragInProgress, isFalse);
    expect(controller.activeHandlePointer, isNull);

    router.route(const PointerMoveEvent(pointer: pointer, position: Offset(40, 40)));
    expect(host.endpointQueries, [last]);
  });
  test('滚动同步的端点查询点与 move 路径同口径（H1 修正），不用 raw 手指位置', () {
    final host = _RecordingHost();
    final controller = SelectionMagnifierHandleController(host);

    // 手指按在 caret 底下方 11px 的手柄区（AOSP 典型抓取姿态）。
    const caretBottom = Offset(100, 100);
    const finger = Offset(100, 111);
    host.anchor = (globalBottom: caretBottom, lineHeight: 16);

    controller.begin(.end, finger);
    expect(host.endpointQueries, isEmpty, reason: 'begin 不应触发端点重解析');

    // move 路径：首个 move 同步处理，产出 H1 修正后的查询点。
    controller.update(finger);
    expect(host.endpointQueries, hasLength(1));
    final moveQuery = host.endpointQueries.single;
    // 使用实际抓取位置：不移动手指时，查询点保持在原文字行中心。
    expect(moveQuery.dx, closeTo(100, 1e-9));
    expect(moveQuery.dy, closeTo(caretBottom.dy - host.anchor!.lineHeight / 2, 1e-9));

    // 滚动同步路径（手指静止、内容滚动）：查询点必须与 move 口径一致，
    // 而不是 raw 手指位置（后者落在低约一行处 → 端点两行间跳变）。
    controller.syncEndpointToLastDragPosition(finger);
    expect(host.endpointQueries, hasLength(2));
    final syncQuery = host.endpointQueries.last;
    expect(syncQuery, moveQuery);
    expect(syncQuery, isNot(finger));
  });

  test('无 H1 锚点（begin 时端点几何不可用）滚动同步回退 raw 位置', () {
    final host = _RecordingHost()..anchor = null;
    final controller = SelectionMagnifierHandleController(host);

    const finger = Offset(50, 60);
    controller.begin(.start, finger);
    controller.syncEndpointToLastDragPosition(finger);

    expect(host.endpointQueries.single, finger);
  });
}
