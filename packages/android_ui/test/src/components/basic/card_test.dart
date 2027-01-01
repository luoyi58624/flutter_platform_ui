import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  const page = Color(0xffeeeeee);
  const blue = Color(0xff2255aa);
  const red = Color(0xffaa2233);
  const white = Color(0xffffffff);

  Widget host(Widget child) {
    Components.instance = const AndroidComponents();
    return Directionality(
      textDirection: .ltr,
      child: App(
        child: Div(
          style: const .new(alignment: .topLeft, padding: .all(24)),
          child: child,
        ),
      ),
    );
  }

  testWidgets('文字变体卡片不预设底色，未声明背景时继承祖先，移除后恢复继承', (tester) async {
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
              style: const Style(vars: {Tokens.card: AndroidCardThemeData(variant: .text)})
                  .merge(const Style(vars: {#custom: true}).merge(outer)),
              child: Card(
                style: const Style(vars: {Tokens.card: AndroidCardThemeData(variant: .text)}).merge(inner),
                child: reader,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await show();
    expect(background, white);
    expect(
      tester
          .widget<Div>(
            find
                .descendant(
                  of: find.byType(Card).last,
                  matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.container == true),
                )
                .first,
          )
          .style
          ?.bgColor,
      isNull,
    );
    expect(tester.getSize(find.byType(Card).first).height, 24);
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

  testWidgets('传递卡片背景色时保留焦点、禁用、选中及区域语义', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      host(
        Card(
          child: '内容',
          focusNode: node,
          autofocus: true,
          disabled: true,
          selected: false,
          semanticLabel: '订单详情',
          style: const Style(bgColor: blue),
        ),
      ),
    );
    final card = tester.widget<Div>(
      find
          .descendant(
            of: find.byType(Card),
            matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.container == true),
          )
          .first,
    );
    expect(card.focusNode, same(node));
    expect(card.autofocus, isTrue);
    expect(card.disabled, isTrue);
    expect(card.semantics!.properties.selected, isFalse);
    expect(card.semantics!.properties.label, '订单详情');
    expect(card.style!.vars![Tokens.currentBgColor], blue);
  });

  testWidgets('只传递显式底色，不把悬停态颜色提前注入正文', (tester) async {
    const hover = Style(bgColor: red);
    await tester.pumpWidget(
      host(
        const Card(
          style: .new(
            vars: {Tokens.card: AndroidCardThemeData(variant: .text)},
            bgColor: blue,
            onHover: hover,
          ),
          child: '正文',
        ),
      ),
    );
    final card = tester.widget<Div>(
      find
          .descendant(
            of: find.byType(Card),
            matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.container == true),
          )
          .first,
    );
    expect(card.style!.vars![Tokens.currentBgColor], blue);
    expect(card.style!.onHover?.bgColor, red);
  });
}
