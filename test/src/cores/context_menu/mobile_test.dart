import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Components extends ElComponents {
  final transition = ElPopupTransition.slide();

  @override
  ElPopupTransition? Function(BuildContext) get contextMenuTransitionBuilder => (context) {
    expect(ElComponentProvider.of(context), same(this));
    expect(ElPopup.maybeOf(context), isNull);
    return transition;
  };

  @override
  ElMenuStyle Function(BuildContext) get menuStyleBuilder => (context) {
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
}
