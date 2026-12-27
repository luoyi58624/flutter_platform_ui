import 'package:core_widgets/cores.dart' show DragEventDetails;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('consumeDelta clamps over-consumption without reversing remaining delta', () {
    final event = DragEventDetails(
      originalEvent: PointerMoveEvent(),
      globalPosition: Offset.zero,
      localPosition: Offset.zero,
      delta: const Offset(10, -5),
    );

    expect(event.consumeDelta(const Offset(20, -2)), Offset(10, -2));

    expect(event.remainingDelta, const Offset(0, -3));

    event.consumeDelta(const Offset(0, -10));

    expect(event.remainingDelta, Offset.zero);
  });

  test('consumeDelta ignores opposite-direction consumption', () {
    final event = DragEventDetails(
      originalEvent: PointerMoveEvent(),
      globalPosition: Offset.zero,
      localPosition: Offset.zero,
      delta: const Offset(10, 0),
    );

    event.consumeDelta(const Offset(-4, 0));

    expect(event.remainingDelta, const Offset(10, 0));
  });

  test('业务可写属性独立保留，不因共享基类而重置其他余量', () {
    final event = DragEventDetails(
      originalEvent: PointerMoveEvent(),
      globalPosition: Offset(30, 40),
      localPosition: Offset(3, 4),
      delta: Offset(10, 20),
      localDelta: Offset(5, 10),
      remainingDelta: Offset(8, 16),
      remainingLocalDelta: Offset(4, 8),
      pointerCount: 2,
    );
    event.localPosition = Offset(6, 7);
    event.localDelta = Offset(2, 3);
    expect(event.consumeDelta(Offset(double.nan, double.infinity)), Offset.zero);
    event.pointerCount = 1;
    expect([event.globalX, event.globalY, event.localX, event.localY], [30, 40, 6, 7]);
    expect(event.delta, Offset(10, 20));
    expect(event.localDelta, Offset(2, 3));
    expect(event.remainingDelta, Offset(8, 16));
    expect(event.remainingLocalDelta, Offset(4, 8));
    expect(event.consumeAllDelta(), Offset(8, 16));
    expect(event.remainingLocalDelta, Offset.zero);
    expect(event.pointerCount, 1);
  });
}
