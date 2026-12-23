import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _DesktopComponents extends Components {
  @override
  bool get isDesktop => true;
}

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
  Future<Menu> openMenu(
    WidgetTester tester, {
    required List<MenuItem> items,
    Components components = const Components(),
    MenuStyle? style,
  }) async {
    await tester.pumpWidget(
      WidgetsApp(
        key: UniqueKey(),
        color: Color(0xffffffff),
        builder: (_, _) => ComponentProvider(
          components: components,
          child: Overlay.wrap(
            child: ContextMenu(
              style: style,
              menus: items,
              child: Div(style: Style(bgColor: Color(0xffffffff))),
            ),
          ),
        ),
      ),
    );
    await tester.longPressAt(Offset(120, 100));
    await tester.pumpAndSettle();
    return tester.widget<Menu>(find.byType(Menu));
  }

  testWidgets('默认样式读取当前组件作用域，可在全局替换或关闭，局部样式始终优先', (tester) async {
    final original = Menu.defaultStyleBuilder;
    addTearDown(() => Menu.defaultStyleBuilder = original);
    final items = [MenuItem(title: '编辑')];
    final desktop = await openMenu(tester, items: items, components: _DesktopComponents());
    expect(desktop.style, MenuStyle.defaultDesktopStyle);

    Menu.defaultStyleBuilder = (context) {
      expect(Popup.maybeOf(context), isNotNull);
      return MenuStyle(style: Style(fontSize: 18), itemStyle: Style(minHeight: 44));
    };
    final local = MenuStyle(itemStyle: Style(minHeight: 52));
    final custom = await openMenu(tester, items: items, style: local);
    expect(custom.style.style?.fontSize, 18);
    expect(custom.style.itemStyle?.minHeight, 52);

    Menu.defaultStyleBuilder = null;
    expect((await openMenu(tester, items: items, style: local)).style, local);
    expect((await openMenu(tester, items: items)).style, const MenuStyle());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('触屏菜单保留禁用行高度，快捷键不占位但可通过外接键盘执行', (tester) async {
    var copied = false;
    final panel = await openMenu(
      tester,
      items: [
        MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => copied = true),
        MenuItem(title: '粘贴', shortcut: Shortcut.paste, disabled: true),
      ],
    );
    final menu = find.byType(Menu);
    expect(panel.style, MenuStyle.defaultMobileStyle);
    expect(tester.getSize(menu).height, 48 * 2 + 12);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label), findsNothing);

    final modifier = Shortcut.copy.meta ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
    expect(copied, isTrue);
    expect(menu, findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.fuchsia}));

  testWidgets('触屏菜单可局部恢复快捷键，子菜单继承行高和提示策略', (tester) async {
    await openMenu(
      tester,
      style: MenuStyle(shortcutPolicy: .auto, itemStyle: Style(minHeight: 52)),
      items: [
        MenuItem(
          title: '编辑',
          children: [MenuItem(title: '复制', shortcut: Shortcut.copy)],
        ),
      ],
    );
    await tester.tap(find.byWidgetPredicate((w) => w is Text && w.data == '编辑'));
    await tester.pumpAndSettle();
    final menus = find.byType(Menu);
    expect(menus, findsNWidgets(2));
    expect(tester.widget<Menu>(menus.last).style.style?.fontSize, 16);
    expect(tester.getSize(menus.last).height, 52 + 12);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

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
