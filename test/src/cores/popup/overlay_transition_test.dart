import 'package:base_ui/src/cores/popup/overlay_transition.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('未登记的弹层直接展示终态', (tester) async {
    await tester.pumpWidget(
      ElOverlayTransition(
        duration: const Duration(milliseconds: 100),
        builder: (_, controller) {
          expect(controller.isCompleted, isTrue);
          return const SizedBox();
        },
      ),
    );
  });

  testWidgets('更换登记作用域时保留进度，退场中卸载时解除登记', (tester) async {
    final first = OverlayTransitions();
    final second = OverlayTransitions();
    late AnimationController animation;
    Widget overlay(OverlayTransitions owner, int reverseMs) => owner.wrap(
      ElOverlayTransition(
        duration: const Duration(milliseconds: 100),
        reverseDuration: Duration(milliseconds: reverseMs),
        builder: (_, controller) {
          animation = controller;
          return const SizedBox();
        },
      ),
    );

    await tester.pumpWidget(overlay(first, 100));
    await tester.pump(const Duration(milliseconds: 50));
    expect(animation.value, closeTo(.5, .001));
    final original = animation;
    await tester.pumpWidget(overlay(second, 200));
    expect(animation, same(original));
    expect(first.remaining, Duration.zero);
    expect(second.remaining, const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    final closing = second.reverse();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(animation.value, closeTo(.75, .001));
    await tester.pumpWidget(const SizedBox());
    await closing;
    expect(second.remaining, Duration.zero);
  });
}
