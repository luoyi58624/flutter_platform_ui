import 'package:core_widgets/src/cores/div/style/engin/bit_mask.dart';
import 'package:core_widgets/src/cores/div/style/internal/state/build_lifetime.dart';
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

  testWidgets('连续 Div 直接挂载，普通组件不会截断或提供样式', (tester) async {
    await tester.pumpWidget(
      const Div(
        style: .new(color: red, vars: {#x: 42}),
        child: Div(child: Div()),
      ),
    );
    final [root, middle, leaf] = tester.elementList<DivElement>(find.byType(Div)).toList();
    expect(find.byType(BuildLifetime), findsNothing);
    expect(middle.depth - root.depth, 1);
    expect(leaf.depth - middle.depth, 1);
    expect(Div.maybeOf(root), isNull);
    expect(Div.of(leaf).element, same(middle));
    expect(Div.of(leaf).getVar<int>(#x), 42);
    expect(leaf.currentStyle.currentColor, red);
    expect(Div.of(leaf).hasTap, isFalse);
    expect(middle.resourcesForTest.input, isTrue);
    await tester.pumpWidget(const Div(child: Div()));
    expect(middle.resourcesForTest.input, isFalse);
  });

  testWidgets('不同 Div 下的普通读者共享退订节点，读取的仍是各自最近的 Div', (tester) async {
    final values = <int?>[];
    final reader = Builder(
      builder: (context) {
        values.add(Div.of(context).getVar<int>(#x));
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(
      Div(
        child: Row(
          textDirection: .ltr,
          children: [
            for (final x in [1, 2])
              Div(
                style: .new(vars: {#x: x}),
                child: Center(child: reader),
              ),
          ],
        ),
      ),
    );
    expect(find.byType(BuildLifetime), findsOneWidget);
    expect(values, [1, 2]);
    final first = tester.elementList<DivElement>(find.byType(Div)).elementAt(1);
    first.replaceStyleForTest(const .new(vars: {#x: 3}));
    await tester.pump();
    expect(values, [1, 2, 3]);
  });

  testWidgets('capture 不带出 Div，子树仅继承新位置的样式和变量', (tester) async {
    late CapturedThemes captured;
    final source = Div(
      style: const .new(color: red, vars: {#x: 42}),
      child: Builder(
        builder: (context) {
          captured = InheritedTheme.capture(from: context, to: null);
          return const SizedBox.shrink();
        },
      ),
    );
    await tester.pumpWidget(source);
    final key = GlobalKey();
    final child = captured.wrap(Div(key: key));
    await tester.pumpWidget(
      Div(
        style: const .new(color: blue, vars: {#x: 7}),
        child: child,
      ),
    );
    final node = tester.element<DivElement>(find.byKey(key));
    expect(node.currentStyle.currentColor, blue);
    expect(node.currentStyle.vars[#x], 7);
    await tester.pumpWidget(child);
    expect(node.parentForTest, isNull);
    expect(node.currentStyle.vars, isEmpty);
  });

  testWidgets('同一棵 GlobalKey 子树换父后，正文、状态和变量订阅一起迁移', (tester) async {
    final reads = <(int?, bool, Color?)>[];
    final branch = Column(
      key: GlobalKey(),
      textDirection: .ltr,
      children: [
        const Div(),
        Builder(
          builder: (context) {
            final inherited = Div.of(context);
            reads.add((inherited.getVar<int>(#x), inherited.hasTap, inherited.textStyle.color));
            return const SizedBox();
          },
        ),
      ],
    );
    Widget tree(int side) => Row(
      textDirection: .ltr,
      children: [
        for (final i in [0, 1])
          Div(
            key: ValueKey(i),
            style: .new(color: i == 0 ? red : blue, vars: {#x: i}),
            child: side == i ? branch : null,
          ),
      ],
    );
    await tester.pumpWidget(tree(0));
    final [first, child, second] = tester.elementList<DivElement>(find.byType(Div)).toList();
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
    expect(reads, [(0, false, red), (1, false, blue)]);
    second.setPressed(true);
    await tester.pump();
    expect(reads.last, (1, true, blue));
    await tester.pumpWidget(tree(-1));
    expect(second.resourcesForTest.input, isFalse);
  });

  testWidgets('Div 在独立根和嵌套位置间移动，保留普通读者并重连退订关系', (tester) async {
    final key = GlobalKey();
    final values = <(int?, bool)>[];
    late BuildContext reader;
    final branch = Div(
      key: key,
      child: Builder(
        builder: (context) {
          reader = context;
          final view = Div.of(context);
          values.add((view.getVar<int>(#x), view.hasTap));
          return const SizedBox.shrink();
        },
      ),
    );
    Widget tree(bool nested) => nested
        ? Div(
            style: const .new(vars: {#x: 5}),
            child: Center(child: branch),
          )
        : branch;
    await tester.pumpWidget(tree(true));
    final first = reader;
    final host = key.currentContext! as DivElement;
    for (final nested in [false, true, false]) {
      await tester.pumpWidget(tree(nested));
      await tester.pump();
      expect(key.currentContext, same(host));
      expect(reader, same(first));
      expect(values.last, (nested ? 5 : null, false));
      host.setPressed(true);
      await tester.pump();
      expect(values.last, (nested ? 5 : null, true));
      host.setPressed(false);
      await tester.pump();
    }
    await tester.pumpWidget(Div(key: key));
    expect(host.resourcesForTest.input, isFalse);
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
