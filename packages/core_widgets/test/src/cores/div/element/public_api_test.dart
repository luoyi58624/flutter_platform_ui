// 只使用应用可以导入的公开入口，不依赖测试扩展。
import 'package:core_widgets/cores.dart' show Div, DivElement, EventEngin, RenderDiv, StyleEngin;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 验证首帧时序：构造返回时已经解析完成，不依赖 attach 后补写。
class _FirstFrame extends Div {
  const _FirstFrame({required this.inspect, super.key, super.style, super.disabled, super.selected, super.child});

  final void Function(DivElement node, RenderDiv box) inspect;

  @override
  RenderDiv createRenderObject(BuildContext context) {
    final box = super.createRenderObject(context);
    inspect(context as DivElement, box);
    return box;
  }
}

void main() {
  const blue = Color(0xff0000ff), green = Color(0xff00ff00);
  testWidgets('创建即有唯一正确帧：可读父级、禁用和选中；布局才决定 auto 与百分比', (tester) async {
    final key = GlobalKey();
    var created = 0;
    late ResolvedStyle initial;
    await tester.pumpWidget(
      Center(
        child: Div(
          style: const .new(width: 200, color: blue, vars: {#size: 4}),
          child: _FirstFrame(
            key: key,
            selected: true,
            disabled: true,
            style: const .new(
              width: '50%',
              height: 'auto',
              onDisabled: .new(onSelected: .new(bgColor: green)),
            ),
            inspect: (node, box) {
              created++;
              expect(box.attached, isFalse);
              expect(box.hasSize, isFalse);
              expect(DivElement.from(box), same(node));
              expect(node.disabled && node.selected, isTrue);
              initial = box.committedResolvedStyle;
              expect(initial.box.width?.percentPart, 50);
              expect(initial.box.height, isNull);
              expect(initial.textStyle.color, blue);
              expect(initial.vars[#size], 4);
              expect(initial.box.bgColor, green);
            },
          ),
        ),
      ),
    );
    final node = tester.element<DivElement>(find.byKey(key));
    expect(created, 1);
    expect(key.currentContext, same(node));
    expect(node.renderObject.boxSize.width, 100);
    expect(node.currentStyle, same(initial));
    expect(node.targetStyle, same(initial));
    expect(node.focusNode, isNull);
    expect(EventEngin.of(node.renderObject), isNull);
    expect(() => node.renderObject.applyStyle(.initial), throwsStateError);
    expect(() => node.renderObject.updateContent('illegal'), throwsStateError);
    expect(() => node.renderObject.semantics = null, throwsStateError);
    expect(node.currentStyle, same(initial));
  });

  testWidgets('入场起点在构造盒子时已就位，后代继承第一帧而非终点', (tester) async {
    late ResolvedStyle first;
    await tester.pumpWidget(
      Center(
        child: _FirstFrame(
          style: const .new(
            color: green,
            starting: .new(color: blue),
            transition: [.field(.color, .new(milliseconds: 100), Curves.linear)],
          ),
          inspect: (_, box) => first = box.committedResolvedStyle,
          child: const Div(),
        ),
      ),
    );
    final node = tester.element<DivElement>(find.byType(_FirstFrame));
    final child = tester.element<DivElement>(find.byType(Div));
    expect(first.textStyle.color, blue);
    expect(node.currentStyle, same(first));
    expect(child.currentStyle.textStyle.color, blue);
    expect(node.targetStyle.textStyle.color, green);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    expect(child.currentStyle.textStyle.color, green);
  });

  testWidgets('直接读节点不订阅，按键读取变量才重建；晚到退订安全', (tester) async {
    var directBuilds = 0;
    late DivElement seen;
    final reads = <int?>[];
    final child = Column(
      textDirection: .ltr,
      children: [
        Builder(
          builder: (context) {
            directBuilds++;
            seen = Div.of(context).element;
            return const SizedBox();
          },
        ),
        Builder(
          builder: (context) {
            reads.add(Div.of(context).getVar<int>(#x));
            return const SizedBox();
          },
        ),
      ],
    );
    Widget tree(int x, int y) => Div(
      style: .new(vars: {#x: x, #y: y}),
      selected: x == 2,
      child: child,
    );
    await tester.pumpWidget(tree(1, 1));
    final node = tester.element<DivElement>(find.byType(Div));
    final box = node.renderObject;
    expect(seen, same(node));
    expect(node.widget, same(tester.widget<Div>(find.byType(Div))));
    final pushes = <int?>[];
    final selections = <bool>[];
    void onStyle() => pushes.add(node.currentStyle.vars[#x] as int?);
    void onState() => selections.add(node.selected);
    final changes = node.styleChanges..addListener(onStyle);
    node.addInteractionListener(onState);
    await tester.pumpWidget(tree(1, 2));
    await tester.pumpWidget(tree(2, 2));
    await tester.pumpWidget(tree(2, 2));
    expect(directBuilds, 1);
    expect(reads, [1, 2]);
    expect(pushes, [1, 2]);
    expect(selections, [true]);
    expect(node.selected, isTrue);
    node.removeInteractionListener(onState);
    expect(EventEngin.of(box), isNull);
    await tester.pumpWidget(const SizedBox());
    expect(node.mounted, isFalse);
    expect(DivElement.from(box), isNull);
    changes.removeListener(onStyle);
    node.removeInteractionListener(onState);
    expect(() => node.addInteractionListener(onState), throwsStateError);
  });

  testWidgets('目标帧与独立求值一致，动画中只提交中间帧，不把目标当作继承值', (tester) async {
    const rule = Style(
      color: blue,
      onSelected: .new(color: green),
      transition: [.field(.color, .new(milliseconds: 100), Curves.linear)],
    );
    const child = Div(child: 'A');
    Widget tree(bool selected) => Directionality(
      textDirection: .ltr,
      child: Div(style: rule, selected: selected, child: child),
    );
    await tester.pumpWidget(tree(false));
    final [node, leaf] = tester.elementList<DivElement>(find.byType(Div)).toList();
    final independent = StyleEngin(node, rule);
    final frames = <ResolvedStyle>[];
    node.styleChanges.addListener(() => frames.add(node.currentStyle));
    independent.selected = true;
    await tester.pumpWidget(tree(true));
    await tester.pump(const .new(milliseconds: 50));
    expect(node.targetStyle, independent.value);
    expect(node.currentStyle.textStyle.color, isNot(anyOf(blue, green)));
    expect(leaf.currentStyle.textStyle.color, node.currentStyle.textStyle.color);
    expect(frames.last, same(node.currentStyle));
    await tester.pump(const .new(milliseconds: 50));
    expect(node.currentStyle, node.targetStyle);
    expect(leaf.currentStyle.textStyle.color, green);
  });
}
