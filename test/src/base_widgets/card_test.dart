import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import '../cores/div/support/semantics.dart';

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);
  const page = Color(0xffeeeeee);
  const blue = Color(0xff2255aa);
  const red = Color(0xffaa2233);
  const white = Color(0xffffffff);

  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Div(
      style: const Style(alignment: .topLeft, padding: .all(24)),
      child: child,
    ),
  );

  testWidgets('卡片不预设外观，未声明背景时继承祖先，移除后恢复继承', (tester) async {
    late Color background;
    final reader = Builder(
      builder: (context) {
        final theme = Div.of(context);
        background = theme.currentBgColor;
        expect(theme.bgColor, page);
        expect(theme.getVar<bool>(#custom), isTrue);
        return const SizedBox(width: 60, height: 24);
      },
    );
    Future<void> show({Style? outer, Style? inner, Color ancestor = white}) async {
      await tester.pumpWidget(
        host(
          Div(
            style: Style(vars: {Tokens.bgColor: page, Tokens.currentBgColor: ancestor}),
            child: Card(
              style: const Style(vars: {#custom: true}).merge(outer),
              child: Card(style: inner, child: reader),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await show();
    expect(background, white);
    expect(tester.widget<Card>(find.byType(Card).last).style, isNull);
    expect(tester.getSize(find.byType(Card).first), const Size(60, 24));
    await show(outer: const Style(bgColor: blue));
    expect(background, blue);
    await show(
      outer: const Style(bgColor: blue),
      inner: const Style(bgColor: red),
    );
    expect(background, red);
    await show(
      outer: const Style(bgColor: blue),
      inner: const Style(color: white),
    );
    expect(background, blue);
    await show();
    expect(background, white);
    await show(ancestor: red);
    expect(background, red);
  });

  testWidgets('显式 currentBgColor 优先，既不改写卡面底色也不覆盖其他变量', (tester) async {
    const style = Style(bgColor: blue, vars: {Tokens.currentBgColor: red, Tokens.currentColor: white});
    await tester.pumpWidget(
      host(
        Card(
          style: style,
          child: Builder(
            builder: (context) {
              final theme = Div.of(context);
              expect(theme.currentBgColor, red);
              expect(theme.currentColor, white);
              return const SizedBox(width: 40, height: 20);
            },
          ),
        ),
      ),
    );
    expect(tester.renderObject<RenderDiv>(find.byType(Card)).committedResolvedStyle.box.bgColor, blue);
  });

  test('只处理直接声明的背景色，不复制无底色样式或改写状态变体', () {
    const hover = Style(bgColor: red);
    const style = Style(onHover: hover);
    expect(Card(style: style).style, same(style));
    final card = Card(
      style: const Style(bgColor: blue, onHover: hover),
    );
    expect(card.style!.vars, {Tokens.currentBgColor: blue});
    expect(card.style!.onHover, same(hover));
  });

  testWidgets('只有原始点击监听的卡片仍是独立区域，语义边界排除外边距', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Card(
          style: const Style(width: 180, height: 100, margin: .all(12)),
          event: Event(onTap: (_) => taps++),
        ),
      ),
    );
    final card = find.byType(Card);
    binding.expectContainerHit(tester, card, logicalRect: tester.getRect(card).deflate(12));
    expect(tester.getSemantics(card), isSemantics(label: '', isButton: false, hasTapAction: false));
    await tester.tap(card);
    expect(taps, 1);
  });

  testWidgets('卡片不合并正文和内部按钮，读屏可独立激活按钮', (tester) async {
    var copies = 0;
    await tester.pumpWidget(
      host(
        Card(
          child: Column(
            mainAxisSize: .min,
            children: [
              const Div(child: '订单详情'),
              Button(onTap: (_) => copies++, child: '复制单号'),
            ],
          ),
        ),
      ),
    );
    final card = tester.getSemantics(find.byType(Card));
    expect(card, isSemantics(label: '', isButton: false, hasTapAction: false));
    for (final label in ['订单详情', '复制单号']) {
      final child = binding.reachableNodes.singleWhere((node) => node.label == label);
      expect(binding.nodes[card.id]!.children, contains(child.id));
    }
    final button = tester.getSemantics(find.byType(Button));
    button.owner!.performAction(button.id, SemanticsAction.tap);
    expect(copies, 1);
  });
}
