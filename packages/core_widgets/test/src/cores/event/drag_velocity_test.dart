import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/dispatcher_test_host.dart';

void main() {
  testWidgets('速度只拟合末段真实采样；恰好停顿 80ms 有效，多 1ms 不再甩动', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final speeds = <double>[];
    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onHorizontalDragEnd: (e) => speeds.add(e.primaryVelocity!),
    );
    for (final pause in [80, 81]) {
      host.dispatch(PointerDownEvent(pointer: pause));
      var x = 0.0;
      for (var i = 1; i <= 25; i++) {
        final step = i <= 5 ? 12.0 : 2.0;
        x += step;
        host.dispatch(
          PointerMoveEvent(
            pointer: pause,
            position: Offset(x, 0),
            delta: Offset(step, 0),
            timeStamp: Duration(milliseconds: i * 4),
          ),
        );
      }
      host.dispatch(
        PointerUpEvent(
          pointer: pause,
          position: Offset(x, 0),
          timeStamp: Duration(milliseconds: 100 + pause),
        ),
      );
    }
    expect(speeds, [closeTo(500, 0.001), 0.0]);
  });

  for (final sparse in [false, true]) {
    testWidgets('合成 move 不掩盖真实停顿或污染稀疏速度终点：sparse=$sparse', (tester) async {
      final box = _attachedBox();
      Velocity? released;
      final dispatcher = EventEngin(box, null)
        ..event = Event(
          config: EventConfig(dragStartDistance: 3),
          onHorizontalDragStart: (_) {},
          onHorizontalDragEnd: (event) => released = event.velocity,
        );
      addTearDown(dispatcher.dispose);
      final entry = BoxHitTestEntry(box, Offset.zero);
      dispatcher.dispatchTestPointer(PointerDownEvent(pointer: 1, position: Offset.zero), entry);
      dispatcher.dispatchTestPointer(
        PointerMoveEvent(
          pointer: 1,
          position: Offset(10, 0),
          delta: Offset(10, 0),
          timeStamp: Duration(milliseconds: 16),
        ),
        entry,
      );
      final time = Duration(milliseconds: sparse ? 32 : 500);
      final end = Offset(sparse ? 1000 : 10.01, 0);
      dispatcher.dispatchTestPointer(
        PointerMoveEvent(pointer: 1, synthesized: true, position: end, delta: end - Offset(10, 0), timeStamp: time),
        entry,
      );
      dispatcher.dispatchTestPointer(PointerUpEvent(pointer: 1, position: end, timeStamp: time), entry);
      expect(released!.pixelsPerSecond.dx, closeTo(sparse ? 625 : 0, 0.001));
    });
  }
}

_EventTestBox _attachedBox() {
  final owner = PipelineOwner();
  final box = _EventTestBox();
  owner.rootNode = box;
  return box;
}

final class _EventTestBox extends RenderBox {
  _EventTestBox() {
    layout(BoxConstraints.tight(Size(100, 100)));
  }

  @override
  void performLayout() {
    size = constraints.constrain(const Size(100, 100));
  }
}
