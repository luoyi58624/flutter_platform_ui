import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const key = ValueKey('content');
  const duration = Duration(milliseconds: 100);
  const half = Duration(milliseconds: 50);
  const timing = <TransitionStyle>[.field(.opacity, duration, Curves.linear)];
  const Style fadeIn = .new(opacity: 1, starting: .new(opacity: 0), transition: timing);
  const Style fadeOut = .new(opacity: 0, transition: timing);
  final child = find.byKey(key);
  final events = <String>[];
  setUp(events.clear);

  Widget host(
    bool show, {
    Style enter = fadeIn,
    Style? leave = fadeOut,
    bool reverse = false,
    bool enabled = true,
    Widget content = const SizedBox(key: key, width: 48, height: 24),
  }) => Directionality(
    textDirection: .ltr,
    child: TickerMode(
      enabled: enabled,
      child: Center(
        child: Transition(
          show: show,
          enter: enter,
          leave: reverse ? null : leave,
          reverse: reverse,
          onAfterEnter: () => events.add('enter'),
          onAfterLeave: () => events.add('leave'),
          child: content,
        ),
      ),
    ),
  );

  double opacity(WidgetTester tester) => tester.element<DivElement>(find.byType(Div)).currentStyle.box.opacity!;

  testWidgets('倒放与再入场按每个字段的线性时间换向，不要求透明度线性', (tester) async {
    const Style enter = .new(
      width: 200,
      opacity: 1,
      starting: .new(width: 100, opacity: 0),
      transition: [
        .field(.width, duration, Curves.easeOut),
        .field(.opacity, duration, Curves.easeIn, .new(milliseconds: 20)),
      ],
    );
    Future<void> show(bool value) => tester.pumpWidget(host(value, enter: enter, reverse: true));
    void expectFrame(int ms) {
      final width = tester.getSize(find.byType(Div)).width;
      expect(width, closeTo(100 + 100 * Curves.easeOut.transform(ms / 100), .01));
      expect(opacity(tester), closeTo(Curves.easeIn.transform((ms - 20) / 100), .001));
    }

    await show(true);
    await tester.pump(const .new(milliseconds: 80));
    expectFrame(80);
    await show(false);
    expectFrame(80);
    await tester.pump(const .new(milliseconds: 30));
    expectFrame(50);
    await show(true);
    expectFrame(50);
    await tester.pump(const .new(milliseconds: 30));
    expectFrame(80);
    expect(events, isEmpty);
    await tester.pump(const .new(milliseconds: 40));
    expect(events, ['enter']);
    await show(false);
    await tester.pump(half);
    expect(opacity(tester), closeTo(Curves.easeIn.transform(.5), .001));
    await tester.pump(half);
    expect(events, ['enter', 'leave']);
  });

  testWidgets('入场延迟期间直接关闭，不等待未播放的字段', (tester) async {
    const Style enter = .new(
      opacity: 1,
      starting: .new(opacity: 0),
      transition: [.field(.opacity, duration, Curves.linear, duration)],
    );
    await tester.pumpWidget(host(true, enter: enter, reverse: true));
    await tester.pump(half);
    await tester.pumpWidget(host(false, enter: enter, reverse: true));
    await tester.pump();
    expect(events, ['leave']);
    expect(child, findsNothing);
  });

  testWidgets('有限关键帧倒放保留时间，超过终点的帧不增加离场时长', (tester) async {
    const Style enter = .new(
      animation: [
        .new(
          keyframes: {0: .new(opacity: 0), 100: .new(opacity: 1)},
          animationDuration: duration,
          animationTimingFunction: Curves.easeOut,
          animationFillMode: .both,
        ),
      ],
    );
    Future<void> show(bool value) => tester.pumpWidget(host(value, enter: enter, reverse: true));
    await show(true);
    await tester.pump(half);
    await show(false);
    expect(opacity(tester), closeTo(Curves.easeOut.transform(.5), .001));
    await tester.pump(const .new(milliseconds: 25));
    expect(opacity(tester), closeTo(Curves.easeOut.transform(.25), .001));
    await show(true);
    await tester.pump(const .new(milliseconds: 200));
    expect(events, ['enter']);
    await show(false);
    await tester.pump(half);
    expect(opacity(tester), closeTo(Curves.easeOut.transform(.5), .001));
    await tester.pump(half);
    expect(events, ['enter', 'leave']);
  });

  testWidgets('初始隐藏不挂载；入场从 starting 开始，离场等待最慢字段含延时', (tester) async {
    const Style leave = .new(
      opacity: 0,
      transform: .translateY(-24),
      transition: [.field(.opacity, half), .field(.transform, duration, Curves.linear, half)],
    );
    await tester.pumpWidget(host(false));
    expect(child, findsNothing);
    expect(events, isEmpty);
    await tester.pumpWidget(host(true));
    expect(opacity(tester), 0);
    await tester.pump(half);
    expect(opacity(tester), .5);
    await tester.pumpWidget(host(true));
    await tester.pump(half);
    expect(events, ['enter']);
    await tester.pumpWidget(host(false, leave: leave));
    await tester.pump(duration);
    expect(opacity(tester), 0);
    expect(child, findsOneWidget);
    expect(events, ['enter']);
    await tester.pump(half);
    expect(events, ['enter', 'leave']);
    await tester.pump();
    expect(child, findsNothing);
    await tester.pumpWidget(host(true));
    expect(opacity(tester), 0);
  });

  testWidgets('连续换向沿用子树和当前帧，只回调最后完成的阶段', (tester) async {
    await tester.pumpWidget(host(true));
    final original = tester.element(child);
    await tester.pump(half);
    await tester.pumpWidget(host(false));
    expect(opacity(tester), .5);
    await tester.pump(half);
    expect(opacity(tester), .25);
    await tester.pumpWidget(host(true));
    expect(opacity(tester), .25);
    expect(tester.element(child), same(original));
    expect(events, isEmpty);
    await tester.pump(duration);
    await tester.pumpWidget(host(true));
    expect(events, ['enter']);
    expect(tester.element(child), same(original));
  });

  testWidgets('同一张关键帧表可在离场时反向重播，填充末帧不延长生命周期', (tester) async {
    Style motion(AnimationDirection direction) => .new(
      animation: [
        .new(
          keyframes: const {0: .new(opacity: 0), 100: .new(opacity: 1)},
          animationDuration: duration,
          animationTimingFunction: Curves.linear,
          animationDirection: direction,
          animationFillMode: .both,
        ),
      ],
    );
    await tester.pumpWidget(host(true, enter: motion(.normal)));
    expect(opacity(tester), 0);
    await tester.pump(duration);
    expect(opacity(tester), 1);
    expect(events, ['enter']);
    await tester.pumpWidget(host(false, leave: motion(.reverse)));
    expect(opacity(tester), 1);
    await tester.pump(half);
    expect(opacity(tester), .5);
    expect(events, ['enter']);
    await tester.pump(half);
    expect(events, ['enter', 'leave']);
    await tester.pump();
    expect(child, findsNothing);
  });

  testWidgets('无变化或没有离场动画时不等声明时长，不重复回调', (tester) async {
    const Style instant = .new(opacity: 1, starting: .new(opacity: 1), transition: timing);
    await tester.pumpWidget(host(true, enter: instant));
    expect(events, ['enter']);
    await tester.pumpWidget(host(false, leave: null));
    expect(child, findsNothing);
    await tester.pumpWidget(host(false, leave: null));
    expect(events, ['enter', 'leave']);
    expect(child, findsNothing);
  });

  testWidgets('过渡与关键帧都结束才通知，不等子树的循环动画', (tester) async {
    const Style mixed = .new(
      opacity: 1,
      starting: .new(opacity: 0),
      transition: [.field(.opacity, half)],
      animation: [
        .new(
          keyframes: {
            0: .new(transform: .translateY(-8)),
            100: .new(transform: .translateY(0)),
          },
          animationDuration: duration,
        ),
      ],
    );
    const loop = Div(
      style: .new(
        animation: [
          .new(
            keyframes: {0: .new(opacity: 0), 100: .new(opacity: 1)},
            animationDuration: half,
            animationIterationCount: double.infinity,
          ),
        ],
      ),
    );
    await tester.pumpWidget(host(true, enter: mixed, content: loop));
    await tester.pump(half);
    expect(events, isEmpty);
    await tester.pump(half);
    expect(events, ['enter']);
    await tester.pumpWidget(host(false, content: loop));
    await tester.pump(duration);
    await tester.pump();
    expect(events, ['enter', 'leave']);
    expect(find.byType(Div), findsNothing);
  });

  testWidgets('禁用时钟不提前结束，离场途中卸载不通知', (tester) async {
    await tester.pumpWidget(host(true, enabled: false));
    await tester.pump(duration);
    expect(events, isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(host(true));
    await tester.pumpAndSettle();
    expect(events, ['enter']);
    await tester.pumpWidget(host(false));
    await tester.pump(half);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(duration);
    expect(events, ['enter']);
    expect(tester.takeException(), isNull);
  });
}
