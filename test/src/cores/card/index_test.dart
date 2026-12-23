import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/semantics.dart';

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

  testWidgets('暗色和悬停切换时，后代读到的背景跟随卡面', (tester) async {
    late Color background;
    final card = Card(
      style: const Style(
        bgColor: white,
        onDark: Style(
          bgColor: blue,
          onHover: Style(bgColor: red),
        ),
      ),
      child: Builder(
        builder: (context) {
          background = Div.of(context).currentBgColor;
          return const SizedBox(width: 100, height: 60);
        },
      ),
    );
    Future<void> show(Brightness brightness) => tester.pumpWidget(
      ThemeModeProvider(
        data: ThemeModeData(brightness: brightness),
        child: host(card),
      ),
    );
    await show(.light);
    expect(background, white);
    await show(.dark);
    expect(background, blue);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(find.byType(Card)));
    await tester.pumpAndSettle();
    expect(background, red);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(background, blue);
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

  testWidgets('整卡操作不合并正文和内部按钮，读屏可以分别激活', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        Card(
          semanticLabel: '查看订单',
          onTap: (_) => calls.add('card'),
          child: Column(
            mainAxisSize: .min,
            children: [
              const Div(child: '订单详情'),
              Button(onTap: (_) => calls.add('copy'), child: '复制单号'),
            ],
          ),
        ),
      ),
    );
    final card = tester.getSemantics(find.byType(Card));
    expect(card, isSemantics(label: '查看订单', isButton: true, hasTapAction: true));
    for (final label in ['订单详情', '复制单号']) {
      final child = binding.reachableNodes.singleWhere((node) => node.label == label);
      expect(binding.nodes[card.id]!.children, contains(child.id));
    }
    final button = tester.getSemantics(find.byType(Button));
    button.owner!.performAction(button.id, SemanticsAction.tap);
    card.owner!.performAction(card.id, SemanticsAction.tap);
    expect(calls, ['copy', 'card']);
  });
}
