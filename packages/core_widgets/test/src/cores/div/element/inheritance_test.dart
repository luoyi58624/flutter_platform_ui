import 'package:core_widgets/src/cores/div/style/engin/bit_mask.dart';
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/div_test_api.dart';

void main() {
  const red = Color(0xffff0000), blue = Color(0xff0000ff), green = Color(0xff00ff00);
  tearDown(BenchmarkProbe.reset);

  testWidgets('挂载时跨普通容器只解析一次，首帧已包含父节点的正文与变量', (tester) async {
    for (final color in [red, blue]) {
      final stages = <Object, List<String>>{};
      BenchmarkProbe.onCascade = (node, stage, _) => (stages[node] ??= []).add(stage);
      await tester.pumpWidget(
        Div(
          key: UniqueKey(),
          style: .new(color: color, vars: {#ink: color}),
          child: const Padding(
            padding: .all(4),
            child: Div(child: Div()),
          ),
        ),
      );
      final nodes = tester.elementList<DivElement>(find.byType(Div)).toList();
      expect(stages.keys, orderedEquals(nodes));
      for (final element in nodes) {
        expect(stages[element], ['resolve', 'commit']);
        expect(element.currentStyle.currentColor, color);
        expect(element.currentStyle.vars[#ink], color);
      }
      expect(nodes[1].parentForTest, same(nodes.first));
      expect(nodes.last.parentForTest, same(nodes[1]));
    }
  });

  testWidgets('GlobalKey 在两条分支间来回搬移，旧边立刻删除，离树后没有强引用', (tester) async {
    final key = GlobalKey();
    final leaf = Div(key: key, style: const .new(width: 12, height: 8));
    Widget tree(int side) => Row(
      textDirection: .ltr,
      children: [
        for (final i in [0, 1])
          Div(
            key: ValueKey(i),
            style: .new(color: i == 0 ? red : blue),
            child: SizedBox(child: i == side ? leaf : null),
          ),
      ],
    );
    await tester.pumpWidget(tree(0));
    final child = tester.element<DivElement>(find.byKey(key));
    final box = child.renderObject;
    final parents = [
      for (final i in [0, 1]) tester.element<DivElement>(find.byKey(ValueKey(i))),
    ];
    for (var pass = 1; pass <= 20; pass++) {
      final side = pass % 2;
      await tester.pumpWidget(tree(side));
      expect(key.currentContext, same(child));
      expect(child.renderObject, same(box));
      expect(child.parentForTest, same(parents[side]));
      expect(parents[side].resourcesForTest.children, 1);
      expect(parents[1 - side].resourcesForTest.children, 0);
      parents[1 - side].replaceStyleForTest(const .new(color: green));
      expect(child.currentStyle.currentColor, side == 0 ? red : blue);
    }
    await tester.pumpWidget(tree(-1));
    expect(child.mounted, isFalse);
    expect(DivElement.from(box), isNull);
    for (final parent in parents) {
      expect(parent.resourcesForTest.children, 0);
    }
  });

  testWidgets('局部字段不遍历后代；显式颜色仅阻止该分支，其他兄弟仍深度更新', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Div(
          style: .new(width: 100, color: red),
          child: Row(
            children: [
              Div(child: Div()),
              Div(
                style: .new(color: green),
                child: Div(),
              ),
              Div(),
            ],
          ),
        ),
      ),
    );
    final nodes = tester.elementList<DivElement>(find.byType(Div)).toList();
    final root = nodes.first;
    expect(root.resourcesForTest.children, 3);
    final resolves = <Object>[];
    BenchmarkProbe.onCascade = (node, stage, _) {
      if (stage == 'resolve') resolves.add(node);
    };
    root.replaceStyleForTest(const .new(width: 150, color: red));
    expect(resolves, [root]);
    resolves.clear();
    root.replaceStyleForTest(const .new(width: 150, color: blue));
    expect(resolves, [root, nodes[1], nodes[2], nodes[5]]);
    expect(nodes.map((e) => e.currentStyle.currentColor), [blue, blue, blue, green, green, blue]);
    nodes[3].replaceStyleForTest(null);
    expect(nodes[4].currentStyle.currentColor, blue);
  });

  testWidgets('子级提交中同步改变另一条边，旧的兄弟快照不会覆盖新父', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Column(
          children: [
            Div(
              style: .new(color: red),
              child: Row(children: [Div(), Div()]),
            ),
            Div(style: .new(color: green)),
          ],
        ),
      ),
    );
    final [first, a, b, next] = tester.elementList<DivElement>(find.byType(Div)).toList();
    final log = <Color?>[];
    b.styleChanges.addListener(() => log.add(b.currentStyle.currentColor));
    a.styleChanges.addListener(
      () => b.updateInputs(
        styleParent: next,
        style: null,
        event: null,
        semantics: null,
        disabled: false,
        selected: false,
        environmentStates: 0,
        themeSwitch: null,
      ),
    );
    first.replaceStyleForTest(const .new(color: blue));
    expect(first.resourcesForTest.children, 1);
    expect(next.resourcesForTest.children, 1);
    expect(a.currentStyle.currentColor, blue);
    expect(b.currentStyle.currentColor, green);
    expect(log, [green]);
    next.replaceStyleForTest(const .new(color: red));
    expect(log, [green, red]);
  });

  testWidgets('捕获的主题引用先于使用者销毁，不再继承旧颜色或变量', (tester) async {
    late CapturedThemes captured;
    final key = GlobalKey();
    final overlay = Div(key: key);
    final host = Div(
      style: const .new(color: red, vars: {#x: 42}),
      child: Builder(
        builder: (context) {
          captured = InheritedTheme.capture(from: context, to: null);
          return const SizedBox.shrink();
        },
      ),
    );
    Widget tree({required bool showHost, required bool showOverlay}) => Column(
      textDirection: .ltr,
      children: [showHost ? host : const SizedBox(), if (showOverlay) captured.wrap(overlay)],
    );
    await tester.pumpWidget(tree(showHost: true, showOverlay: false));
    await tester.pumpWidget(tree(showHost: true, showOverlay: true));
    final child = tester.element<DivElement>(find.byKey(key));
    final source = child.parentForTest!;
    expect(child.currentStyle.currentColor, red);
    expect(child.currentStyle.vars[#x], 42);
    await tester.pumpWidget(tree(showHost: false, showOverlay: true));
    expect(source.mounted, isFalse);
    expect(child.parentForTest, isNull);
    expect(child.currentStyle.textStyle.color, ResolvedStyle.initial.textStyle.color);
    expect(child.currentStyle.vars, isEmpty);
    await tester.pumpWidget(tree(showHost: false, showOverlay: false));
    await tester.pumpWidget(tree(showHost: false, showOverlay: true));
    final again = tester.element<DivElement>(find.byKey(key));
    expect(again.parentForTest, isNull);
    expect(again.currentStyle.vars, isEmpty);
  });

  testWidgets('同一层捕获主题换来源，保留节点，正文和按键订阅都迁到新父级', (tester) async {
    final captures = <int, CapturedThemes>{};
    final sources = [
      for (final i in [0, 1])
        Div(
          key: ValueKey(i),
          style: .new(color: i == 0 ? red : blue, vars: {#x: i}),
          child: Builder(
            builder: (context) {
              captures[i] = InheritedTheme.capture(from: context, to: null);
              return const SizedBox.shrink();
            },
          ),
        ),
    ];
    final reads = <(int?, bool)>[];
    final overlay = Column(
      textDirection: .ltr,
      children: [
        const Div(),
        Builder(
          builder: (context) {
            final inherited = Div.of(context);
            reads.add((inherited.getVar<int>(#x), inherited.hasTap));
            return const SizedBox();
          },
        ),
      ],
    );
    Widget tree(int? source) =>
        Column(textDirection: .ltr, children: [...sources, if (source != null) captures[source]!.wrap(overlay)]);
    await tester.pumpWidget(tree(null));
    await tester.pumpWidget(tree(0));
    final [first, second, child] = tester.elementList<DivElement>(find.byType(Div)).toList();
    expect(child.currentStyle.currentColor, red);
    expect(first.resourcesForTest.input, isTrue);
    await tester.pumpWidget(tree(1));
    expect(tester.element(find.byType(Div).last), same(child));
    expect(child.parentForTest, same(second));
    expect(child.currentStyle.currentColor, blue);
    expect(child.currentStyle.vars[#x], 1);
    expect(first.resourcesForTest.children, 0);
    expect(first.resourcesForTest.input, isFalse);
    expect(second.resourcesForTest.input, isTrue);
    first.replaceStyleForTest(const .new(color: green, vars: {#x: 8}));
    await tester.pump();
    expect(reads, [(0, false), (1, false)]);
    second.setPressed(true);
    await tester.pump();
    expect(reads.last, (1, true));
  });

  for (final block in [false, true]) {
    testWidgets('主题传播只传继承字段，活动变体只遮挡颜色：$block', (tester) async {
      const tree = Div(
        style: .new(
          width: 80,
          color: red,
          cursor: SystemMouseCursors.click,
          onDark: .new(width: 90, color: blue, cursor: SystemMouseCursors.text),
        ),
        child: Div(
          style: .new(onHover: .new(color: green)),
          child: Div(),
        ),
      );
      Widget theme(Brightness brightness) => ThemeModeProvider(
        data: .new(brightness: brightness, duration: .zero),
        child: tree,
      );
      await tester.pumpWidget(theme(.light));
      final [root, middle, leaf] = tester.elementList<DivElement>(find.byType(Div)).toList();
      if (block) middle.setHover(true);
      final log = <Object, Set<TransitionField>>{};
      BenchmarkProbe.onCascade = (node, stage, fields) {
        if (stage == 'resolve') log[node] = (fields as FieldMask).fields.toSet();
      };
      await tester.pumpWidget(theme(.dark));
      expect(root.currentStyle.box.width?.pxPart, 90);
      final pass = <TransitionField>{if (!block) .color, .cursor};
      expect(log[middle], pass);
      expect(log[leaf], pass);
      expect(leaf.currentStyle.currentColor, block ? green : blue);
      expect(leaf.currentStyle.inheritedBox.cursor, SystemMouseCursors.text);
      middle.setHover(false);
      expect(leaf.currentStyle.currentColor, blue);
    });
  }
}
