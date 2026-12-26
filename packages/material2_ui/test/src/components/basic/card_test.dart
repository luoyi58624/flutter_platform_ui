import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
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
    expect(tester.widget<Card>(find.byType(Card).last).style?.bgColor, isNull);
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

  test('传递卡片背景色时保留焦点、禁用、选中及区域语义', () {
    final node = FocusNode();
    addTearDown(node.dispose);
    final card = Card(
      focusNode: node,
      autofocus: true,
      disabled: true,
      selected: false,
      semanticLabel: '订单详情',
      style: const Style(bgColor: blue),
    );
    expect(card.focusNode, same(node));
    expect(card.autofocus, isTrue);
    expect(card.disabled, isTrue);
    expect(card.semantics.properties.selected, isFalse);
    expect(card.semantics.properties.label, '订单详情');
    expect(card.style!.vars, {Tokens.currentBgColor: blue});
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
}
