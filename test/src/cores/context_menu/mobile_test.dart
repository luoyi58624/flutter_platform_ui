import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Components extends Components {
  final transition = PopupTransition.slide();

  @override
  PopupTransition? Function(BuildContext) get contextMenuTransitionBuilder => (context) {
    expect(ComponentProvider.of(context), same(this));
    expect(Popup.maybeOf(context), isNull);
    return transition;
  };

  @override
  MenuStyle Function(BuildContext) get menuStyleBuilder => (context) {
    expect(ComponentProvider.of(context), same(this));
    expect(Popup.maybeOf(context), isNotNull);
    return MenuStyle(itemStyle: Style(minHeight: 52));
  };
}

void main() {
  testWidgets('触发区构建过渡，弹层构建菜单样式，局部过渡优先', (tester) async {
    final components = _Components();
    Future<Popup> popup([PopupTransition? transition]) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: Color(0xffffffff),
          builder: (_, _) => ComponentProvider(
            components: components,
            child: Overlay.wrap(
              child: ContextMenu(
                transition: transition,
                menus: [MenuItem(title: '复制')],
                child: Div(style: Style(bgColor: Color(0xffffffff))),
              ),
            ),
          ),
        ),
      );
      return tester.widget<Popup>(find.byType(Popup));
    }

    final preset = await popup();
    expect(preset.transition, same(components.transition));
    expect(preset.triggers, {PopupTrigger.rightClick, PopupTrigger.longPress});
    final local = PopupTransition.expand();
    expect((await popup(local)).transition, same(local));
    await tester.longPressAt(Offset(120, 100));
    await tester.pumpAndSettle();
    expect(tester.widget<Menu>(find.byType(Menu)).style.itemStyle?.minHeight, 52);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
