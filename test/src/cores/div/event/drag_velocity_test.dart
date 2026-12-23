import 'package:base_ui/base_ui.dart' show ElEvent, ElEventConfig;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;
import 'package:base_ui/src/cores/div/event/dispatcher.dart' show EventDispatcher;

import '../support/dispatcher_test_host.dart';

void main() {
  for (final sparse in [false, true]) {
    testWidgets('合成 move 不掩盖真实停顿或污染稀疏速度终点：sparse=$sparse', (tester) async {
      final box = _attachedBox();
      Velocity? released;
      final dispatcher = EventDispatcher(box)
        ..event = ElEvent(
          config: ElEventConfig(dragStartDistance: 3),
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
