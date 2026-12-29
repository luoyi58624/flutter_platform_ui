import 'package:core_widgets/cores.dart' show Div, DivElement, RenderDiv;
import 'package:core_widgets/src/cores/div/element/element.dart' show DivElementTestAccess, DivInput;
import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivTestAccess;
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:core_widgets/style.dart' show Style, TransitionStyle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyframe_fill.dart' as keyframe_fill;
import 'ticker_mode.dart' as ticker_mode;

void main() {
  group('keyframe_fill', keyframe_fill.main);
  group('ticker_mode', ticker_mode.main);

  const half = Duration(milliseconds: 50);
  const duration = Duration(milliseconds: 100);
  const motion = <TransitionStyle>[
    .fields({.width, .height}, duration, Curves.linear),
  ];
  tearDown(BenchmarkProbe.reset);

  Widget wrap(Style style, {Widget? child, double limit = 700}) => Directionality(
    textDirection: .ltr,
    child: TickerMode(
      enabled: true,
      child: Center(
        child: ConstrainedBox(
          constraints: .new(maxWidth: limit),
          child: Div(style: style, child: child),
        ),
      ),
    ),
  );

  RenderDiv rendered(WidgetTester tester) => tester.renderObject<RenderDiv>(find.byType(Div));

  testWidgets('声明时序、零时长、未匹配变体、空关键帧不分配驱动或订阅时钟', (tester) async {
    BenchmarkProbe.reset();
    await tester.pumpWidget(wrap(const .new(width: 20, transition: motion)));
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    await tester.pumpWidget(wrap(const .new(width: 20, height: 5, transition: [.field(.width)])));
    await tester.pumpWidget(wrap(const .new(width: 30, transition: [.all(.zero)])));
    await tester.pumpWidget(
      wrap(
        const .new(
          width: 40,
          onHover: .new(width: 48, transition: motion),
          animation: [.new(keyframes: {}, animationDuration: duration, animationIterationCount: double.infinity)],
        ),
      ),
    );
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
    expect(element.resourcesForTest.ticker, isFalse);
    expect(element.resourcesForTest.ticking, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
    element.setHover(true);
    expect(BenchmarkProbe.animDriverInstantiateCount, 1);
    expect(element.resourcesForTest.ticker, isTrue);
    await tester.pump();
    await tester.pump(duration);
    expect(box.size.width, 48);
    expect(element.resourcesForTest.ticker, isFalse);
    expect(element.resourcesForTest.ticking, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('真实两轴同时过渡到 auto：目标、当前帧与布局值分开，结束后跟随内容', (tester) async {
    Widget tree(bool auto, double width, double height) => wrap(
      .new(width: auto ? 'auto' : 100, height: auto ? 'auto' : 30, margin: const .all(5), transition: motion),
      child: SizedBox(width: width, height: height),
    );
    await tester.pumpWidget(tree(false, 220, 50));
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    expect(element.targetStyle, same(box.committedResolvedStyle));
    await tester.pumpWidget(tree(true, 335, 90));
    expect(element.targetStyle.box.width, isNull);
    expect(element.targetStyle.box.height, isNull);
    expect(box.committedResolvedStyle.box.width?.pxPart, 100);
    expect(box.boxSize, const Size(100, 30));
    expect(box.measuringForTest, isFalse);
    await tester.pump();
    BenchmarkProbe.reset();
    await tester.pump(half);
    expect(box.committedResolvedStyle.box.width?.pxPart, 217.5);
    expect(box.boxSize, const Size(217.5, 60));
    expect(box.size, const Size(227.5, 70));
    expect(element.targetStyle.box.width, isNull);
    await tester.pump(half);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    expect(box.committedResolvedStyle.box.width, isNull);
    expect(box.committedResolvedStyle.box.height, isNull);
    expect(box.boxSize, const Size(335, 90));
    await tester.pumpWidget(tree(true, 410, 110));
    expect(box.boxSize, const Size(410, 110));
    expect(element.resourcesForTest.ticker, isFalse);
    await tester.pumpWidget(tree(false, 250, 44));
    expect(box.boxSize, const Size(410, 110), reason: '从 auto 出发，冻结的是上次布局的盒，不含 margin');
    await tester.pump();
    await tester.pump(half);
    expect(box.boxSize, const Size(255, 70));
    await tester.pump(half);
    expect(box.boxSize, const Size(100, 30));
  });

  testWidgets('auto 布局前收到纯变量传播，保留两轴待测终点，撤掉动效后归还时间线', (tester) async {
    await tester.pumpWidget(
      wrap(
        const .new(vars: {#tag: 1}),
        child: const Div(
          style: .new(width: 100, height: 30, transition: motion),
          child: SizedBox(width: 320, height: 90),
        ),
      ),
    );
    final nodes = tester.elementList<DivElement>(find.byType(Div));
    final parent = nodes.first, child = nodes.last;
    child.replaceStyleForTest(const .new(width: 'auto', height: 'auto', transition: motion));
    BenchmarkProbe.reset();
    void updateTag(int tag) {
      parent.replaceStyleForTest(.new(vars: {#tag: tag}));
      expect(child.currentStyle.vars[#tag], tag);
      expect(child.targetStyle.vars[#tag], tag);
      expect(child.targetStyle.box.width, isNull);
      expect(child.targetStyle.box.height, isNull);
      expect(parent.resourcesForTest.timeline, isFalse);
    }

    for (final tag in [2, 3]) {
      updateTag(tag);
      expect(child.renderObject.measuringForTest, isTrue);
    }
    await tester.pump();
    await tester.pump(half);
    expect(child.renderObject.boxSize, const Size(210, 60));
    updateTag(4);
    expect(child.renderObject.measuringForTest, isFalse);
    await tester.pump(half);
    expect(child.renderObject.boxSize, const Size(320, 90));
    expect(child.resourcesForTest.ticking, isFalse);
    expect(BenchmarkProbe.cascadeTickCount, 3, reason: '只解析三次父声明，不重新求子级或重启过渡');
    // 再从 auto 出发，中途移除过渡时必须立即归还时间线。
    child.replaceStyleForTest(const .new(width: 100, height: 30, transition: motion));
    expect(child.resourcesForTest.ticking, isTrue);
    child.replaceStyleForTest(const .new(width: 175, height: 60));
    expect(child.resourcesForTest.ticking, isFalse);
    expect(child.resourcesForTest.timeline, isFalse);
    expect(child.currentStyle, same(child.targetStyle));
  });

  testWidgets('入场也可以从显式尺寸过渡到 auto，重挂不重播', (tester) async {
    final key = GlobalKey();
    final view = Div(
      key: key,
      style: const .new(width: 'auto', height: 20, starting: .new(width: 100), transition: motion),
      child: const SizedBox(width: 240, height: 20),
    );
    Widget tree(bool left) => Directionality(
      textDirection: .ltr,
      child: Row(children: [if (left) view, const SizedBox(width: 8), if (!left) view]),
    );
    await tester.pumpWidget(tree(true));
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    expect(box.size.width, 100);
    await tester.pump();
    await tester.pump(half);
    expect(box.size.width, 170);
    await tester.pump(half);
    expect(box.size.width, 240);
    await tester.pumpWidget(tree(false));
    expect(rendered(tester), same(box));
    expect(box.size.width, 240);
    expect(element.resourcesForTest.ticking, isFalse);
  });

  testWidgets('入场两轴反向：宽从 auto 起步，高向 auto 收尾，首次只提交起点', (tester) async {
    final stages = <String>[];
    BenchmarkProbe.reset();
    BenchmarkProbe.onCascade = (node, stage, _) => stages.add(stage);
    await tester.pumpWidget(
      wrap(
        const .new(
          width: 120,
          height: 'auto',
          starting: .new(width: 'auto', height: 20),
          transition: motion,
        ),
        child: const SizedBox(width: 300, height: 80),
      ),
    );
    final box = rendered(tester);
    final node = DivElement.from(box)!;
    expect(stages, ['resolve', 'commit']);
    expect(node.currentStyle.box.width, isNull);
    expect(node.targetStyle.box.height, isNull);
    expect(box.boxSize, const Size(300, 20));
    await tester.pump();
    await tester.pump(half);
    expect(box.boxSize, const Size(210, 50));
    await tester.pump(half);
    expect(box.boxSize, const Size(120, 80));
    expect(node.currentStyle, node.targetStyle);
  });

  testWidgets('dry/intrinsic 不消费测量；改向和摘树不让前一代 auto 回写', (tester) async {
    await tester.pumpWidget(
      wrap(const .new(width: 100, height: 24, transition: motion), child: const SizedBox(width: 360, height: 40)),
    );
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    element.replaceStyleForTest(const .new(width: 'auto', height: 'auto', transition: motion));
    expect(box.measuringForTest, isTrue);
    box.getDryLayout(const .new(maxWidth: 420));
    box.getMaxIntrinsicWidth(300);
    expect(box.measuringForTest, isTrue);
    element.replaceStyleForTest(const .new(width: 160, height: 48, transition: motion));
    await tester.pump();
    expect(box.measuringForTest, isFalse);
    await tester.pump(half);
    expect(box.boxSize, const Size(130, 36));
    element.replaceStyleForTest(const .new(width: 'auto', height: 'auto', transition: motion));
    expect(box.measuringForTest, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(box.measuringForTest, isFalse);
    expect(element.resourcesForTest.ticker, isFalse);
    expect(element.resourcesForTest.ticking, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('百分比是布局参照，不冻结为断点宽度；等待期间保持当前尺寸', (tester) async {
    const delayed = <TransitionStyle>[.field(.width, duration, Curves.linear, half)];
    Widget frame(Object width, double limit) => wrap(
      .new(width: width, height: 8, transition: delayed),
      limit: limit,
    );
    await tester.pumpWidget(frame(100, 400));
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    await tester.pumpWidget(frame('50%', 400));
    await tester.pump();
    await tester.pump(half);
    expect(box.size.width, 100);
    await tester.pump(half);
    expect(box.size.width, 150);
    await tester.pumpWidget(frame('50%', 300));
    expect(box.size.width, 125);
    await tester.pump(half);
    expect(box.size.width, 150);
    expect(element.targetStyle.box.width?.percentPart, 50);
  });

  testWidgets('关键帧的首帧只提交一次；结束及摘除按基础声明恢复', (tester) async {
    const animation = Style(
      opacity: .7,
      width: 20,
      height: 20,
      starting: .new(opacity: .05),
      transition: [.all()],
      animation: [
        .new(
          keyframes: {0: .new(opacity: .2), 100: .new(opacity: .8)},
          animationDuration: duration,
          animationTimingFunction: Curves.linear,
        ),
      ],
    );
    final stages = <String>[];
    BenchmarkProbe.reset();
    BenchmarkProbe.onCascade = (node, stage, _) => stages.add(stage);
    await tester.pumpWidget(wrap(animation));
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    expect(stages, ['resolve', 'commit']);
    expect(element.targetStyle.box.opacity, .7);
    expect(box.committedResolvedStyle.box.opacity, closeTo(.2, .0001));
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
    await tester.pump();
    await tester.pump(half);
    expect(box.committedResolvedStyle.box.opacity, closeTo(.5, .0001));
    await tester.pump(half);
    expect(box.committedResolvedStyle.box.opacity, .7);
    expect(element.resourcesForTest.ticker, isFalse);
    expect(element.resourcesForTest.ticking, isFalse);
    expect(BenchmarkProbe.cascadeTickCount, 1);
  });

  testWidgets('关键帧无延迟填充时首帧保留基础值，撤下轨道不补过渡', (tester) async {
    await tester.pumpWidget(
      wrap(
        const .new(
          opacity: .6,
          animation: [
            .new(
              keyframes: {0: .new(opacity: .2), 100: .new(opacity: .8)},
              animationDuration: duration,
              animationDelay: half,
            ),
          ],
        ),
      ),
    );
    final box = rendered(tester);
    final element = DivElement.from(box)!;
    expect(box.committedResolvedStyle.box.opacity, .6);
    await tester.pump();
    await tester.pump(half);
    expect(box.committedResolvedStyle.box.opacity, closeTo(.2, .0001));
    element.replaceStyleForTest(const .new(opacity: .4, transition: [.field(.opacity)]));
    expect(box.committedResolvedStyle.box.opacity, .4);
    expect(element.resourcesForTest.ticker, isFalse);
    expect(element.hasActiveAnimationsForTest, isFalse);
  });
}
