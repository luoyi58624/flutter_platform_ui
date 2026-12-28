import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/render/div.dart' show RenderDivTestAccess;
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../../support/layout.dart';

void main() {
  for (final duration in [Duration.zero, Duration(milliseconds: -10)]) {
    testWidgets('时长 $duration 的无限动画不占用样式字段或调度帧', (tester) async {
      for (final fill in AnimationFillMode.values) {
        await tester.pumpWidget(
          Div(
            style: Style(
              opacity: 0.6,
              animation: [
                Animation(
                  keyframes: {0: Style(opacity: 0.2), 100: Style(opacity: 0.8)},
                  animationDuration: duration,
                  animationIterationCount: double.infinity,
                  animationFillMode: fill,
                ),
              ],
            ),
          ),
        );
        final render = tester.renderObject<RenderDiv>(find.byType(Div));
        expect(render.committedResolvedStyle.box.opacity, 0.6);
        expect(tester.hasRunningAnimations, isFalse);
      }
    });

    testWidgets('时长 $duration 的有限动画保留延迟和交替方向的分数终态', (tester) async {
      await tester.pumpWidget(
        Div(
          style: Style(
            opacity: 0.6,
            animation: [
              Animation(
                keyframes: {0: Style(opacity: 0.2), 100: Style(opacity: 0.8)},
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
      final render = tester.renderObject<RenderDiv>(find.byType(Div));
      await tester.pump();
      await tester.pump(Duration(milliseconds: 99));
      expect(render.committedResolvedStyle.box.opacity, closeTo(0.2, 1e-9));
      await tester.pump(Duration(milliseconds: 1));
      expect(render.committedResolvedStyle.box.opacity, closeTo(0.65, 1e-9));
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  for (final fill in AnimationFillMode.values) {
    for (final direction in AnimationDirection.values) {
      testWidgets('动态添加关键帧：$fill / $direction 的延迟与分数迭代终态', (tester) async {
        final key = GlobalKey();
        Widget build(List<Animation>? animations) => Directionality(
          textDirection: TextDirection.ltr,
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: Div(
              key: key,
              style: Style(width: 4, height: 4, opacity: 0.6, animation: animations),
            ),
          ),
        );
        await tester.pumpWidget(build(null));
        await tester.pumpWidget(
          build([
            Animation(
              keyframes: const {0: Style(opacity: 0.2), 100: Style(opacity: 0.8)},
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
        final render = tester.renderObject<RenderDiv>(find.byKey(key));
        void expectOpacity(double value) {
          expect(render.committedResolvedStyle.box.opacity, closeTo(value, 1e-9));
          expect(render.targetStyleForTest.box.opacity, 0.6);
        }

        final startReversed =
            direction == AnimationDirection.reverse || direction == AnimationDirection.alternateReverse;
        final fillsBefore = fill == AnimationFillMode.backwards || fill == AnimationFillMode.both;
        final before = fillsBefore ? (startReversed ? 0.8 : 0.2) : 0.6;
        expectOpacity(before);
        await tester.pump(const Duration(milliseconds: 50));
        expectOpacity(before);
        await tester.pump(const Duration(milliseconds: 100));
        expectOpacity(0.5);
        await tester.pump(const Duration(milliseconds: 75));
        final fillsAfter = fill == AnimationFillMode.forwards || fill == AnimationFillMode.both;
        final endReversed = direction == AnimationDirection.reverse || direction == AnimationDirection.alternate;
        final after = fillsAfter ? (endReversed ? 0.65 : 0.35) : 0.6;
        expectOpacity(after);
        await tester.pump(const Duration(milliseconds: 75));
        expectOpacity(after);
      });
    }
  }
}
