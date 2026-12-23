import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Components extends ElComponents {
  final transition = ElPopupTransition.slide();

  @override
  ElContextMenuTransitionBuilder get contextMenuTransitionBuilder => (context) {
    expect(ElComponentProvider.of(context), same(this));
    expect(ElPopup.maybeOf(context), isNull);
    return transition;
  };

  @override
  ElMenuStyleBuilder get menuStyleBuilder => (context) {
    expect(ElComponentProvider.of(context), same(this));
    expect(ElPopup.maybeOf(context), isNotNull);
    return ElMenuStyle(itemStyle: ElStyle(minHeight: 52));
  };
}

void main() {
  testWidgets('触发区构建过渡，弹层构建菜单样式，局部过渡优先', (tester) async {
    final components = _Components();
    Future<ElPopup> popup([ElPopupTransition? transition]) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: Color(0xffffffff),
          builder: (_, _) => ElComponentProvider(
            components: components,
            child: Overlay.wrap(
              child: ElContextMenu(
                transition: transition,
                menus: [ElMenuItem(title: '复制')],
                child: ElView(style: ElStyle(bgColor: Color(0xffffffff))),
              ),
            ),
          ),
        ),
      );
      return tester.widget<ElPopup>(find.byType(ElPopup));
    }

    final preset = await popup();
    expect(preset.transition, same(components.transition));
    expect(preset.triggers, {ElPopupTrigger.rightClick, ElPopupTrigger.longPress});
    final local = ElPopupTransition.expand();
    expect((await popup(local)).transition, same(local));
    await tester.longPressAt(Offset(120, 100));
    await tester.pumpAndSettle();
    expect(tester.widget<ElMenu>(find.byType(ElMenu)).style.itemStyle?.minHeight, 52);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('长按打开共用菜单，覆盖面板样式后仍保留移动端行高和触控行为', (tester) async {
    var calls = 0;
    final changes = <bool>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: ElContextMenu(
            style: ElMenuStyle(itemStyle: ElStyle(color: Color(0xff123456))),
            menus: [
              ElMenuItem(title: '复制', onPressed: () => calls++),
              ElMenuItem.divider(),
              ElMenuItem(title: '粘贴', disabled: true),
            ],
            onOpenChanged: changes.add,
            child: ElView(style: ElStyle(bgColor: Color(0xffffffff))),
          ),
        ),
      ),
    );
    final transition = tester.widget<ElPopup>(find.byType(ElPopup)).transition;
    expect(transition?.duration, Duration(milliseconds: 260));
    expect(transition?.reverseDuration, Duration(milliseconds: 200));
    await tester.longPressAt(Offset(120, 100));
    await tester.pumpAndSettle();
    final style = tester.widget<ElMenu>(find.byType(ElMenu)).style;
    expect(style.style?.boxShadow, isNotEmpty);
    expect(style.style?.borderRadius, isNotNull);
    expect(style.itemStyle?.minHeight, 48);
    expect(style.itemStyle?.color, Color(0xff123456));
    final disabledRow = find.byWidgetPredicate((w) => w is ElView && w.disabled);
    expect(tester.getSize(disabledRow).height, greaterThanOrEqualTo(48));
    await tester.tap(disabledRow);
    await tester.pumpAndSettle();
    expect(changes, [true]);
    await tester.tap(find.byType(ElText).first);
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(calls, 1);
    expect(find.byType(ElMenu), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
