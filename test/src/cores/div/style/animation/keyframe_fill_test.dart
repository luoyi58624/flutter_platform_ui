import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/div/render/view.dart' show ViewRenderTestAccess;
import 'package:flutter_test/flutter_test.dart';

import '../../../../../support/layout.dart';

void main() {
  for (final duration in [Duration.zero, Duration(milliseconds: -10)]) {
    testWidgets('时长 $duration 的无限动画不占用样式字段或调度帧', (tester) async {
      for (final fill in ElAnimationFillMode.values) {
        await tester.pumpWidget(
          ElView(
            style: ElStyle(
              opacity: 0.6,
              animation: [
                ElAnimation(
                  keyframes: {0: ElStyle(opacity: 0.2), 100: ElStyle(opacity: 0.8)},
                  animationDuration: duration,
                  animationIterationCount: double.infinity,
                  animationFillMode: fill,
                ),
              ],
            ),
          ),
        );
        final render = tester.renderObject<ElRenderView>(find.byType(ElView));
        expect(render.committedResolvedStyle.box.opacity, 0.6);
        expect(tester.hasRunningAnimations, isFalse);
      }
    });

    testWidgets('时长 $duration 的有限动画保留延迟和交替方向的分数终态', (tester) async {
      await tester.pumpWidget(
        ElView(
          style: ElStyle(
            opacity: 0.6,
            animation: [
              ElAnimation(
                keyframes: {0: ElStyle(opacity: 0.2), 100: ElStyle(opacity: 0.8)},
                animationDuration: duration,
                animationDelay: Duration(milliseconds: 100),
                animationIterationCount: 1.25,
                animationTimingFunction: Curves.linear,
                animationDirection: .alternate,
                animationFillMode: .both,
              ),
            ],
          ),
        ),
      );
      final render = tester.renderObject<ElRenderView>(find.byType(ElView));
      await tester.pump();
      await tester.pump(Duration(milliseconds: 99));
      expect(render.committedResolvedStyle.box.opacity, closeTo(0.2, 1e-9));
      await tester.pump(Duration(milliseconds: 1));
      expect(render.committedResolvedStyle.box.opacity, closeTo(0.65, 1e-9));
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  for (final fill in ElAnimationFillMode.values) {
    for (final direction in ElAnimationDirection.values) {
      testWidgets('动态添加关键帧：$fill / $direction 的延迟与分数迭代终态', (tester) async {
        final key = GlobalKey();
        Widget build(List<ElAnimation>? animations) => Directionality(
          textDirection: TextDirection.ltr,
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: ElView(
              key: key,
              style: ElStyle(width: 4, height: 4, opacity: 0.6, animation: animations),
            ),
          ),
        );
        await tester.pumpWidget(build(null));
        await tester.pumpWidget(
          build([
            ElAnimation(
              keyframes: const {0: ElStyle(opacity: 0.2), 100: ElStyle(opacity: 0.8)},
              animationDuration: const Duration(milliseconds: 100),
              animationDelay: const Duration(milliseconds: 100),
              animationIterationCount: 1.25,
              animationTimingFunction: Curves.linear,
              animationFillMode: fill,
              animationDirection: direction,
            ),
          ]),
        );
        await tester.pump();
        final render = tester.renderObject<ElRenderView>(find.byKey(key));
        void expectOpacity(double value) {
          expect(render.committedResolvedStyle.box.opacity, closeTo(value, 1e-9));
          expect(render.targetStyleForTest.box.opacity, 0.6);
        }

        final startReversed =
            direction == ElAnimationDirection.reverse || direction == ElAnimationDirection.alternateReverse;
        final fillsBefore = fill == ElAnimationFillMode.backwards || fill == ElAnimationFillMode.both;
        final before = fillsBefore ? (startReversed ? 0.8 : 0.2) : 0.6;
        expectOpacity(before);
        await tester.pump(const Duration(milliseconds: 50));
        expectOpacity(before);
        await tester.pump(const Duration(milliseconds: 100));
        expectOpacity(0.5);
        await tester.pump(const Duration(milliseconds: 75));
        final fillsAfter = fill == ElAnimationFillMode.forwards || fill == ElAnimationFillMode.both;
        final endReversed = direction == ElAnimationDirection.reverse || direction == ElAnimationDirection.alternate;
        final after = fillsAfter ? (endReversed ? 0.65 : 0.35) : 0.6;
        expectOpacity(after);
        await tester.pump(const Duration(milliseconds: 75));
        expectOpacity(after);
      });
    }
  }
}
