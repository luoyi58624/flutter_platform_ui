import 'package:core_widgets/cores.dart' show EventDetails, EventEngin, PanZoomEventDetails, PointerEventDetails;
import 'package:core_widgets/event.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/dispatcher_test_host.dart';
import '../div/support/div_test_api.dart';
import '../div/support/widget_test_host.dart';

void main() {
  setUp(EventEngin.debugReset);

  group('Pointer pan zoom', () {
    testWidgets('start / update / end each fire', (tester) async {
      final phases = <String>[];
      PanZoomEventDetails? updateEvent;
      PointerEventDetails? endEvent;
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(
            onPointerPanZoomStart: (_) => phases.add('pointerPanZoomStart'),
            onPointerPanZoomUpdate: (e) {
              phases.add('pointerPanZoomUpdate');
              updateEvent = e;
            },
            onPointerPanZoomEnd: (e) {
              phases.add('pointerPanZoomEnd');
              endEvent = e;
            },
          ),
        ),
      );
      final pointer = TestPointer(11, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pointer.panZoomStart(const Offset(50, 50)));
      await tester.sendEventToBinding(
        pointer.panZoomUpdate(const Offset(50, 50), pan: const Offset(10, 5), scale: 1.5, rotation: 0.1),
      );
      await tester.sendEventToBinding(pointer.panZoomEnd());
      await tester.pump();

      expect(phases, ['pointerPanZoomStart', 'pointerPanZoomUpdate', 'pointerPanZoomEnd']);
      expect(updateEvent!.scale, 1.5);
      expect(updateEvent!.rotation, closeTo(0.1, 1e-9));
      expect(updateEvent!.delta, const Offset(10, 5));
      expect(updateEvent!.globalPosition, const Offset(60, 55));
      expect(endEvent!.globalPosition, const Offset(60, 55));
    });

    testWidgets('update delta is per-event panDelta instead of cumulative pan', (tester) async {
      final deltas = <Offset>[];
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(onPointerPanZoomUpdate: (e) => deltas.add(e.delta)),
        ),
      );
      final pointer = TestPointer(12, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pointer.panZoomStart(const Offset(50, 50)));
      await tester.sendEventToBinding(pointer.panZoomUpdate(const Offset(50, 50), pan: const Offset(10, 5)));
      await tester.sendEventToBinding(pointer.panZoomUpdate(const Offset(50, 50), pan: const Offset(14, 2)));
      await tester.sendEventToBinding(pointer.panZoomEnd());
      await tester.pump();

      expect(deltas, [const Offset(10, 5), const Offset(4, -3)]);
    });

    testWidgets('ROUTE-5A: PanZoomStart stop keeps update and end on the same route', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final childPhases = <String>[];
      final parentPhases = <String>[];

      host.rootDispatcher.event = Event(
        onPointerPanZoomStart: (_) => parentPhases.add('pointerPanZoomStart'),
        onPointerPanZoomUpdate: (_) => parentPhases.add('pointerPanZoomUpdate'),
        onPointerPanZoomEnd: (_) => parentPhases.add('pointerPanZoomEnd'),
      );
      host.leafDispatcher.event = Event(
        onPointerPanZoomStart: (event) {
          childPhases.add('pointerPanZoomStart');
          event.stopPropagation();
        },
        onPointerPanZoomUpdate: (_) => childPhases.add('pointerPanZoomUpdate'),
        onPointerPanZoomEnd: (_) => childPhases.add('pointerPanZoomEnd'),
      );

      host.dispatch(const PointerPanZoomStartEvent(pointer: 31, position: Offset(50, 50)));
      host.dispatch(
        const PointerPanZoomUpdateEvent(
          pointer: 31,
          position: Offset(50, 50),
          pan: Offset(10, 5),
          panDelta: Offset(10, 5),
        ),
      );
      host.dispatch(const PointerPanZoomEndEvent(pointer: 31, position: Offset(50, 50)));

      expect(childPhases, ['pointerPanZoomStart', 'pointerPanZoomUpdate', 'pointerPanZoomEnd']);
      expect(parentPhases, isEmpty, reason: '祖先不能收到没有配对 Start 的 PanZoom update/terminal');
    });
  });

  testWidgets('ROUTE-5B: ScaleStart stop keeps update and end on the same route', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final childPhases = <String>[];
    final parentPhases = <String>[];

    host.rootDispatcher.event = Event(
      onScaleStart: (_) => parentPhases.add('scaleStart'),
      onScaleUpdate: (_) => parentPhases.add('scaleUpdate'),
      onScaleEnd: (_) => parentPhases.add('scaleEnd'),
    );
    host.leafDispatcher.event = Event(
      onScaleStart: (event) {
        childPhases.add('scaleStart');
        event.stopPropagation();
      },
      onScaleUpdate: (_) => childPhases.add('scaleUpdate'),
      onScaleEnd: (_) => childPhases.add('scaleEnd'),
    );

    host.dispatch(const PointerDownEvent(pointer: 32, position: Offset(100, 100), kind: PointerDeviceKind.touch));
    host.dispatch(
      const PointerMoveEvent(
        pointer: 32,
        position: Offset(150, 100),
        delta: Offset(50, 0),
        kind: PointerDeviceKind.touch,
      ),
    );
    host.dispatch(
      const PointerMoveEvent(
        pointer: 32,
        position: Offset(180, 100),
        delta: Offset(30, 0),
        kind: PointerDeviceKind.touch,
      ),
    );
    host.dispatch(const PointerUpEvent(pointer: 32, position: Offset(180, 100), kind: PointerDeviceKind.touch));

    expect(childPhases, ['scaleStart', 'scaleUpdate', 'scaleEnd']);
    expect(parentPhases, isEmpty, reason: '祖先不能收到没有配对 Start 的 Scale update/terminal');
  });

  testWidgets('双指缩放和旋转默认由内向外传播，两个更新回调各自只截断本次更新', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    String? stop;
    Event listener(String name) {
      void record(String label, EventDetails event) {
        calls.add('$name.$label');
        if (name == 'child' && stop == label) event.stopPropagation();
      }

      return Event(
        onScaleStart: (e) => record('scaleStart', e),
        onScaleUpdate: (e) => record('scaleUpdate', e),
        onRotationUpdate: (e) => record('rotationUpdate', e),
        onScaleEnd: (e) => record('scaleEnd', e),
      );
    }

    host.rootDispatcher.event = listener('parent');
    host.leafDispatcher.event = listener('child');
    host.dispatch(PointerDownEvent(pointer: 51, position: Offset(40, 100)));
    host.dispatch(PointerDownEvent(pointer: 52, position: Offset(120, 100)));
    host.dispatch(PointerMoveEvent(pointer: 52, position: Offset(180, 100), delta: Offset(60, 0)));
    expect(calls, ['child.scaleStart', 'parent.scaleStart']);

    calls.clear();
    stop = 'rotationUpdate';
    host.dispatch(PointerMoveEvent(pointer: 52, position: Offset(180, 110), delta: Offset(0, 10)));
    expect(calls, ['child.scaleUpdate', 'child.rotationUpdate', 'parent.scaleUpdate']);

    calls.clear();
    stop = 'scaleUpdate';
    host.dispatch(PointerMoveEvent(pointer: 52, position: Offset(180, 120), delta: Offset(0, 10)));
    expect(calls, ['child.scaleUpdate', 'child.rotationUpdate', 'parent.rotationUpdate']);

    calls.clear();
    stop = null;
    host.dispatch(PointerMoveEvent(pointer: 52, position: Offset(180, 130), delta: Offset(0, 10)));
    expect(calls, ['child.scaleUpdate', 'child.rotationUpdate', 'parent.scaleUpdate', 'parent.rotationUpdate']);

    calls.clear();
    host.dispatch(PointerUpEvent(pointer: 51, position: Offset(40, 100)));
    host.dispatch(PointerUpEvent(pointer: 52, position: Offset(180, 130)));
    expect(calls, ['child.scaleEnd', 'parent.scaleEnd']);
  });

  for (final cancel in [false, true]) {
    testWidgets('${cancel ? '指针取消' : '内层截断 ScaleEnd'}时，已开始的祖先收到 ScaleCancel', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final calls = <String>[];
      host.leafDispatcher.event = Event(
        onScaleStart: (_) => calls.add('child.scaleStart'),
        onScaleEnd: (event) {
          calls.add('child.scaleEnd');
          event.stopPropagation();
        },
        onScaleCancel: (_) => calls.add('child.scaleCancel'),
      );
      host.rootDispatcher.event = Event(
        onScaleStart: (_) => calls.add('parent.scaleStart'),
        onScaleEnd: (_) => calls.add('parent.scaleEnd'),
        onScaleCancel: (_) => calls.add('parent.scaleCancel'),
      );
      host.dispatch(PointerDownEvent(pointer: 53, position: Offset(50, 50)));
      host.dispatch(PointerMoveEvent(pointer: 53, position: Offset(100, 50), delta: Offset(50, 0)));
      host.dispatch(cancel ? PointerCancelEvent(pointer: 53) : PointerUpEvent(pointer: 53, position: Offset(100, 50)));
      final childEnd = cancel ? 'child.scaleCancel' : 'child.scaleEnd';
      expect(calls, ['child.scaleStart', 'parent.scaleStart', childEnd, 'parent.scaleCancel']);
      for (final dispatcher in host.dispatchers) {
        expect(dispatcher.debugRetainedStates, isNot(contains('scale')));
      }
    });
  }

  testWidgets('双指 ScaleStart 显式停止后，祖先不再接收本轮任何缩放回调，两个触点都释放', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final phases = <String>[];
    host.rootDispatcher.event = Event(
      onScaleStart: (_) => phases.add('scaleStart'),
      onScaleUpdate: (_) => phases.add('scaleUpdate'),
      onRotationUpdate: (_) => phases.add('rotationUpdate'),
      onScaleCancel: (_) => phases.add('scaleCancel'),
      onScaleEnd: (_) => phases.add('scaleEnd'),
    );
    host.leafDispatcher.event = Event(
      onScaleStart: (event) => event.stopPropagation(),
      onScaleEnd: (_) => phases.add('scaleEnd'),
    );
    host.dispatch(PointerDownEvent(pointer: 54, position: Offset(40, 100)));
    host.dispatch(PointerDownEvent(pointer: 55, position: Offset(120, 100)));
    host.dispatch(PointerMoveEvent(pointer: 55, position: Offset(180, 100), delta: Offset(60, 0)));
    expect(host.rootDispatcher.debugRetainedStates, isNot(contains('scale')));
    host.dispatch(PointerMoveEvent(pointer: 55, position: Offset(180, 120), delta: Offset(0, 20)));
    host.dispatch(PointerUpEvent(pointer: 54, position: Offset(40, 100)));
    host.dispatch(PointerUpEvent(pointer: 55, position: Offset(180, 120)));
    expect(phases, ['scaleEnd']);
  });

  testWidgets('中层 ScaleStart 停止传播并同步移除自身，内层保留手势且外层不能补起步', (_) async {
    final host = DispatcherTestHost.chain(depth: 3);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.leafDispatcher.event = Event(
      onScaleStart: (_) => calls.add('child.start'),
      onScaleUpdate: (_) => calls.add('child.update'),
      onScaleEnd: (_) => calls.add('child.end'),
    );
    host.dispatchers[1].event = Event(
      onScaleStart: (event) {
        calls.add('middle.start');
        event.stopPropagation();
        host.dispatchers[1].event = null;
      },
    );
    host.rootDispatcher.event = Event(onScaleStart: (_) => calls.add('parent.start'));
    host.dispatch(PointerDownEvent(pointer: 56, position: Offset(50, 50)));
    host.dispatch(PointerMoveEvent(pointer: 56, position: Offset(100, 50), delta: Offset(50, 0)));
    host.dispatch(PointerMoveEvent(pointer: 56, position: Offset(150, 50), delta: Offset(50, 0)));
    host.dispatch(PointerUpEvent(pointer: 56, position: Offset(150, 50)));
    expect(calls, ['child.start', 'middle.start', 'child.update', 'child.end']);
  });

  testWidgets('SCALE-CANCEL-1: 双指缩放开始时宿主与祖先都收到两根手指的点击取消', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final childCancels = <int>[];
    final parentCancels = <int>[];
    var scaleStarts = 0;

    host.rootDispatcher.event = Event(onTapDown: (_) {}, onTapCancel: (event) => parentCancels.add(event!.pointer));
    host.leafDispatcher.event = Event(
      onTapDown: (_) {},
      onTapCancel: (event) => childCancels.add(event!.pointer),
      onScaleStart: (_) => scaleStarts++,
      onScaleUpdate: (_) {},
    );

    host.dispatch(const PointerDownEvent(pointer: 41, position: Offset(70, 100), kind: PointerDeviceKind.touch));
    host.dispatch(const PointerDownEvent(pointer: 42, position: Offset(130, 100), kind: PointerDeviceKind.touch));
    host.dispatch(
      const PointerMoveEvent(
        pointer: 42,
        position: Offset(170, 100),
        delta: Offset(40, 0),
        kind: PointerDeviceKind.touch,
      ),
    );

    expect(scaleStarts, 1);
    expect(childCancels, unorderedEquals([41, 42]));
    expect(parentCancels, unorderedEquals([41, 42]));
  });

  testWidgets('SCALE-META-1: Scale 回调保留真实触点输入实例', (_) async {
    final host = DispatcherTestHost.chain(size: const Size(400, 400));
    addTearDown(host.dispose);
    final originalEvents = <String, Object?>{};
    host.leafDispatcher.event = Event(
      onScaleStart: (event) => originalEvents['scaleStart'] = event.originalEvent,
      onScaleUpdate: (event) => originalEvents['scaleUpdate'] = event.originalEvent,
      onRotationUpdate: (event) => originalEvents['rotationUpdate'] = event.originalEvent,
      onScaleEnd: (event) => originalEvents['scaleEnd'] = event.originalEvent,
    );
    host.dispatch(const PointerDownEvent(pointer: 7001, position: Offset(60, 100)));
    host.dispatch(
      const PointerDownEvent(pointer: 7002, position: Offset(140, 100), timeStamp: Duration(milliseconds: 4)),
    );
    const start = PointerMoveEvent(
      pointer: 7002,
      position: Offset(200, 100),
      delta: Offset(60, 0),
      timeStamp: Duration(milliseconds: 20),
    );
    const update = PointerMoveEvent(
      pointer: 7002,
      position: Offset(220, 140),
      delta: Offset(20, 40),
      timeStamp: Duration(milliseconds: 36),
    );
    const end = PointerUpEvent(pointer: 7002, position: Offset(220, 140), timeStamp: Duration(milliseconds: 68));
    host.dispatch(start);
    host.dispatch(update);
    host.dispatch(
      const PointerUpEvent(pointer: 7001, position: Offset(60, 100), timeStamp: Duration(milliseconds: 52)),
    );
    host.dispatch(end);

    expect(originalEvents['scaleStart'], same(start));
    expect(originalEvents['scaleUpdate'], same(update));
    expect(originalEvents['rotationUpdate'], same(update));
    expect(originalEvents['scaleEnd'], same(end));
  });

  testWidgets('SCALE-META-2: 缩放接管时 DragCancel 与 ScaleStart 保留同一真实触点输入', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final originalEvents = <String, Object?>{};
    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onDragStart: (event) => originalEvents['dragStart'] = event.originalEvent,
      onDragCancel: (event) => originalEvents['dragCancel'] = event,
      onScaleStart: (event) => originalEvents['scaleStart'] = event.originalEvent,
    );
    const down = PointerDownEvent(pointer: 23, position: Offset.zero);
    const move = PointerMoveEvent(pointer: 23, position: Offset(4, 0), delta: Offset(4, 0));
    const secondDown = PointerDownEvent(pointer: 24, position: Offset(100, 0));
    const secondMove = PointerMoveEvent(pointer: 24, position: Offset(160, 0), delta: Offset(60, 0));
    host.dispatch(down);
    host.dispatch(move);
    host.dispatch(secondDown);
    await tester.pump();
    host.dispatch(secondMove);

    expect(originalEvents['dragStart'], same(move));
    final scaleInput = originalEvents['scaleStart'];
    expect([secondDown, secondMove].any((input) => identical(input, scaleInput)), isTrue);
    expect(originalEvents['dragCancel'], same(scaleInput));
  });

  testWidgets('SCALE-7: 同一轮输入同时触发 PointerMove 和 ScaleStart', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    var pointerMoves = 0;
    var scaleStarts = 0;
    host.leafDispatcher.event = Event(
      onPointerMove: (_) => pointerMoves++,
      onScaleStart: (_) => scaleStarts++,
      onScaleUpdate: (_) {},
    );

    host.dispatch(const PointerDownEvent(pointer: 41, position: Offset(100, 100), kind: PointerDeviceKind.touch));
    host.dispatch(
      const PointerMoveEvent(
        pointer: 41,
        position: Offset(150, 100),
        delta: Offset(50, 0),
        kind: PointerDeviceKind.touch,
      ),
    );

    expect(scaleStarts, 1);
    expect(pointerMoves, 1);
  });
}
