import 'package:core_widgets/core_widgets.dart' show Event, EventConfig;
import 'package:core_widgets/src/cores/div/event/dispatcher.dart' show EventDispatcher;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import '../support/dispatcher_test_host.dart';

void main() {
  setUp(EventDispatcher.debugReset);

  testWidgets('ORDER-1: raw、tap 终止与 drag 生命周期保持固定顺序', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final phases = <String>[];

    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onPointerDown: (_) => phases.add('pointerDown'),
      onDragDown: (_) => phases.add('dragDown'),
      onTapDown: (_) => phases.add('tapDown'),
      onPointerMove: (_) => phases.add('pointerMove'),
      onTapCancel: (_) => phases.add('tapCancel'),
      onDragStart: (_) => phases.add('dragStart'),
      onDragUpdate: (_) => phases.add('dragUpdate'),
      onPointerCancel: (_) => phases.add('pointerCancel'),
      onDragCancel: (_) => phases.add('dragCancel'),
    );

    host.dispatch(
      const PointerDownEvent(
        pointer: 1,
        position: Offset.zero,
        kind: PointerDeviceKind.touch,
        timeStamp: Duration.zero,
      ),
    );
    expect(phases, ['pointerDown', 'dragDown', 'tapDown']);

    host.dispatch(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 16),
      ),
    );
    expect(phases, ['pointerDown', 'dragDown', 'tapDown', 'pointerMove', 'dragStart']);

    host.dispatch(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(8, 0),
        delta: Offset(4, 0),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 32),
      ),
    );
    expect(phases, ['pointerDown', 'dragDown', 'tapDown', 'pointerMove', 'dragStart', 'pointerMove', 'dragUpdate']);

    host.dispatch(
      const PointerCancelEvent(
        pointer: 1,
        position: Offset(8, 0),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 48),
      ),
    );
    expect(phases, [
      'pointerDown',
      'dragDown',
      'tapDown',
      'pointerMove',
      'dragStart',
      'pointerMove',
      'dragUpdate',
      'pointerCancel',
      'dragCancel',
      'tapCancel',
    ]);
  });

  testWidgets('ORDER-2: 未接受 drag 时 pointer cancel 先发 raw 再终止 tap', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final phases = <String>[];

    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 100),
      onPointerDown: (_) => phases.add('pointerDown'),
      onTapDown: (_) => phases.add('tapDown'),
      onPointerCancel: (_) => phases.add('pointerCancel'),
      onTapCancel: (_) => phases.add('tapCancel'),
    );

    host.dispatch(
      const PointerDownEvent(
        pointer: 2,
        position: Offset.zero,
        kind: PointerDeviceKind.touch,
        timeStamp: Duration.zero,
      ),
    );
    host.dispatch(
      const PointerCancelEvent(
        pointer: 2,
        position: Offset.zero,
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 16),
      ),
    );

    expect(phases, ['pointerDown', 'tapDown', 'pointerCancel', 'tapCancel']);
  });
}
