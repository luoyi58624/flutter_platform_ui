import 'dart:ui' show SemanticsAction;

import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Widget host(Widget child, {Brightness mode = .light}) {
    Components.instance = const AndroidComponents();
    return Directionality(
      textDirection: .ltr,
      child: ThemeModeProvider(
        data: ThemeModeData(brightness: mode),
        child: App(
          child: Center(child: SizedBox(width: 320, child: child)),
        ),
      ),
    );
  }

  final card = find.byType(Card);
  final waves = find.byWidgetPredicate(
    (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
  );
  const row = ListTile(title: '账户');

  testWidgets('四种卡面复用基础 Card，列表贴边，只有默认卡片有投影', (tester) async {
    for (final variant in ComponentVariant.values) {
      await tester.pumpWidget(
        host(
          Card(
            style: .new(vars: {Tokens.card: AndroidCardThemeData(variant: variant)}),
            child: const ListGroup(children: [row]),
          ),
        ),
      );
      final style = tester
          .widget<Div>(
            find
                .descendant(
                  of: card,
                  matching: find.byWidgetPredicate(
                    (w) => w is Div && w.style?.width == '100%' && w.semantics?.container == true,
                  ),
                )
                .first,
          )
          .style!;
      expect(style.bgColor, variant == .text ? null : const Color(0xffffffff));
      expect(style.boxShadow, variant == .base ? AndroidShadow.card : null);
      expect(style.border != null, variant == .outline);
      expect(style.borderRadius, BorderRadius.circular(8));
      expect(style.clipBehavior, Clip.antiAlias);
      expect(tester.getRect(find.byWidget(row)), tester.getRect(card));
      final scope = Div.of(tester.element(find.byWidget(row)));
      expect(scope.currentBgColor, variant == .text ? scope.bgColor : scope.cardColor);
      final press = await tester.startGesture(tester.getCenter(card));
      await tester.pump();
      expect(waves, findsNothing);
      await press.up();
    }
  });

  testWidgets('平面卡片区分明暗主题，自定义半透明卡面传递合成底色和对比前景', (tester) async {
    const body = SizedBox(height: 40);
    StyleContext scope() => Div.of(tester.element(find.byWidget(body)));
    for (final mode in Brightness.values) {
      await tester.pumpWidget(
        host(
          const Card(
            style: .new(vars: {Tokens.card: AndroidCardThemeData(variant: .flat)}),
            child: body,
          ),
          mode: mode,
        ),
      );
      expect(scope().currentBgColor, mode == .dark ? const Color(0xff252525) : const Color(0xffffffff));
      expect(scope().currentColor, scope().textColor);
    }
    const tint = Color(0xcc000000);
    await tester.pumpWidget(
      host(
        Div(
          style: .new(
            vars: {Tokens.card: Style(bgColor: tint, borderRadius: .circular(13))},
          ),
          child: const Card(
            style: .new(boxShadow: []),
            child: body,
          ),
        ),
      ),
    );
    final style = tester
        .widget<Div>(
          find
              .descendant(
                of: card,
                matching: find.byWidgetPredicate(
                  (w) => w is Div && w.style?.width == '100%' && w.semantics?.container == true,
                ),
              )
              .first,
        )
        .style!;
    expect(style.bgColor, tint);
    expect(style.borderRadius, BorderRadius.circular(13));
    expect(style.boxShadow, isEmpty);
    expect(scope().currentBgColor, Color.alphaBlend(tint, scope().bgColor));
    expect(scope().currentColor, white);
    expect(style.iconColor, white);
  });

  testWidgets('整卡支持波纹、键盘和读屏，event.onTap 一次只激活一次', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Card(
            event: .new(onTap: (_) => taps++),

            child: const SizedBox(height: 72),
          ),
        ),
      ),
    );
    expect(tester.getSemantics(card), isSemantics(isButton: true, hasTapAction: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(taps, 1);
    final press = await tester.startGesture(tester.getCenter(card));
    await tester.pump();
    expect(waves, findsOneWidget);
    await press.up();
    await tester.pumpAndSettle();
    expect(taps, 2);
    expect(waves, findsNothing);
    final node = tester.getSemantics(card);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    expect(taps, 3);
  });

  testWidgets('加载条贴齐卡面，加载时保留正文并阻止卡片和内部按钮激活', (tester) async {
    var outer = 0, inner = 0;
    final button = IconButton(icon: Icons.favorite, onTap: (_) => inner++);
    Widget page(bool loading) => host(
      Card(
        style: .new(vars: {Tokens.card: AndroidCardThemeData(loading: loading)}),
        event: .new(onTap: (_) => outer++),
        child: Padding(
          padding: const .fromLTRB(24, 18, 12, 10),
          child: StopPropagation(child: button),
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    final bounds = tester.getRect(card);
    final element = tester.element(find.byWidget(button));
    await tester.tap(find.byWidget(button));
    await tester.pumpAndSettle();
    expect(inner, 1);
    expect(outer, 0);
    await tester.pumpWidget(page(true));
    final bar = find.byType(Progress);
    expect(tester.getRect(bar), bounds.topLeft & Size(bounds.width, 3));
    expect(tester.widget<Progress>(bar).color, const Color(0xff6200ee));
    expect(tester.getRect(card), bounds);
    expect(tester.element(find.byWidget(button)), same(element));
    expect(TickerMode.valuesOf(element).enabled, isFalse);
    await tester.tapAt(bounds.center);
    await tester.tapAt(tester.getCenter(find.byWidget(button)));
    await tester.pump();
    expect(outer, 0);
    expect(inner, 1);
    expect(waves, findsNothing);
    await tester.pumpWidget(page(false));
    expect(bar, findsNothing);
    expect(tester.element(find.byWidget(button)), same(element));
    expect(TickerMode.valuesOf(element).enabled, isTrue);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(outer, 1);
  });
}
