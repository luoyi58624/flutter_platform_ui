import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/selection/core/core.dart';
import 'package:base_ui/src/cores/selection/core/session.dart';
import 'package:flutter/gestures.dart' show GestureBinding, PointerCancelEvent, PointerMoveEvent, PointerUpEvent;
import 'package:flutter_test/flutter_test.dart';

class _RecordingHost extends Fake implements SelectionBackend {
  final endpointQueries = <Offset>[];
  @override
  final attached = true;
  @override
  final enabled = true;
  @override
  final isCollapsed = false;
  @override
  final bindingIdentity = Object();
  @override
  final ValueNotifier<SelectionEndpointsInfo?> endpointsListenable = ValueNotifier(null);
  @override
  Iterable<Listenable> get geometryDependencies => const [];
  @override
  Object prepareHandle(SelectionHandleSide side) => side;
  @override
  bool isAnchorValid(Object anchor) => true;
  @override
  List<SelectionScrollTarget> scrollTargets(SelectionHit? origin) => [];
  @override
  void refreshGeometry() {}
  @override
  ({bool changed, SelectionHandleSide side}) moveHandle(
    Object anchor,
    SelectionHandleSide side,
    Offset globalPosition,
  ) {
    endpointQueries.add(globalPosition);
    return (changed: false, side: side);
  }

  SelectionSession session({int Function()? nowMicros}) {
    final session = SelectionSession(this, policy: SelectionSessionPolicy(), nowMicros: nowMicros);
    addTearDown(endpointsListenable.dispose);
    addTearDown(session.dispose);
    return session;
  }
}

class _PositionHost extends _RecordingHost {
  ({String member, int offset}) current = (member: 'first', offset: 5);

  @override
  ({bool changed, SelectionHandleSide side}) moveHandle(
    Object anchor,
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
    final controller = host.session(nowMicros: () => micros);
    controller.beginHandleDrag(.end, Offset.zero);
    micros = 400000;
    controller.updateHandleDrag(const Offset(20, 20));
    expect(host.current, (member: 'second', offset: 8));
    micros = 450000;
    controller.endHandleDrag();
    expect(host.current, (member: 'second', offset: 8));
  });

  test('抬起时提交合帧内的最后一次移动，忽略抬起坐标的漂移', () {
    var micros = 0;
    const pointer = 42;
    final host = _RecordingHost();
    final controller = host.session(nowMicros: () => micros);
    controller.beginHandleDrag(.end, Offset.zero, pointer: pointer);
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
    final controller = host.session();
    controller.beginHandleDrag(.end, Offset.zero, pointer: pointer);
    final router = GestureBinding.instance.pointerRouter;

    router.route(const PointerMoveEvent(pointer: pointer, position: last));
    router.route(const PointerCancelEvent(pointer: pointer, position: Offset(30, 30)));
    expect(controller.isHandleDragInProgress, isFalse);
    expect(controller.activePointer, isNull);

    router.route(const PointerMoveEvent(pointer: pointer, position: Offset(40, 40)));
    expect(host.endpointQueries, [last]);
  });
  test('滚动同步的端点查询点与 move 路径同口径，不用 raw 手指位置', () {
    final host = _RecordingHost();
    final controller = host.session();

    // 手指按在 caret 底下方 11px 的手柄区（AOSP 典型抓取姿态）。
    const caretBottom = Offset(100, 100);
    const finger = Offset(100, 111);
    final SelectionHandleEndpoint edge = (
      side: .end,
      globalPosition: const Offset(100, 84),
      lineHeight: 16,
      visible: true,
      textDirection: .ltr,
      handleColor: null,
    );
    host.endpointsListenable.value = (
      start: edge,
      end: edge,
      isCollapsed: false,
      fieldBounds: null,
      dockViewport: null,
      toolbarAnchor: null,
    );

    controller.beginHandleDrag(.end, finger);
    expect(host.endpointQueries, isEmpty, reason: 'begin 不应触发端点重解析');

    // move 路径：首个 move 同步处理，产出 偏移修正后的查询点。
    controller.updateHandleDrag(finger);
    expect(host.endpointQueries, hasLength(1));
    final moveQuery = host.endpointQueries.single;
    // 使用实际抓取位置：不移动手指时，查询点保持在原文字行中心。
    expect(moveQuery.dx, closeTo(100, 1e-9));
    expect(moveQuery.dy, closeTo(caretBottom.dy - edge.lineHeight / 2, 1e-9));

    // 滚动同步路径（手指静止、内容滚动）：查询点必须与 move 口径一致，
    // 而不是 raw 手指位置（后者落在低约一行处 → 端点两行间跳变）。
    controller.syncSelectionAfterLayout();
    expect(host.endpointQueries, hasLength(2));
    final syncQuery = host.endpointQueries.last;
    expect(syncQuery, moveQuery);
    expect(syncQuery, isNot(finger));
  });

  test('无 抓取锚点（begin 时端点几何不可用）滚动同步回退 raw 位置', () {
    final host = _RecordingHost();
    final controller = host.session();

    const finger = Offset(50, 60);
    controller.beginHandleDrag(.start, finger);
    controller.syncSelectionAfterLayout();

    expect(host.endpointQueries.single, finger);
  });
}
