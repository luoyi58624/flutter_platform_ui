import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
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
  Finder label(String title) => find.byWidgetPredicate((w) => w is Text && w.data == title);

  Color? background(WidgetTester tester, String title) {
    final row = find.ancestor(
      of: label(title),
      matching: find.byWidgetPredicate((w) => w is Div && w.event?.onTap != null),
    );
    return tester.renderObject<RenderDiv>(row.first).committedResolvedStyle.box.bgColor;
  }

  Future<Menu> openMenu(
    WidgetTester tester, {
    required List<MenuItem> items,
    Components components = const Components(),
    Style? rootStyle,
    MenuStyle? style,
  }) async {
    await tester.pumpWidget(
      WidgetsApp(
        key: UniqueKey(),
        color: Color(0xffffffff),
        builder: (_, _) => ComponentProvider(
          components: components,
          style: rootStyle,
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

  testWidgets('按需读取菜单项：空列表不打开，命令变化不需要重建触发区域', (tester) async {
    final key = GlobalKey<PopupState>();
    var items = const <MenuItem>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: ContextMenu(popupKey: key, getMenus: () => items, child: const Div()),
        ),
      ),
    );
    final popup = key.currentState!;
    const position = Offset(80, 80);
    popup.open(position: position);
    expect(popup.isOpen, isFalse);
    for (final title in ['复制', '粘贴']) {
      items = [MenuItem(title: title)];
      popup.open(position: position);
      await tester.pump();
      final menu = tester.widget<Menu>(find.byType(Menu));
      expect(menu.items.single.title, title);
      expect(menu.onClose, isNotNull);
      popup.close(immediate: true);
      await tester.pump();
    }
  });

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
    expect(panel.style.style?.fontWeight, FontWeight.w500);
    expect(tester.getSize(menu).height, 42 * 2 + 8);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label), findsNothing);

    final modifier = Shortcut.copy.meta ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
    expect(copied, isTrue);
    expect(menu, findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.fuchsia}));

  testWidgets('菜单分割线读取组件主题，面板变量和显式分割线颜色逐级优先', (tester) async {
    const global = Color(0xff334455);
    const local = Color(0xff667788);
    const explicit = Color(0xff8899aa);
    Future<Color?> divider([MenuStyle? style]) async {
      await openMenu(
        tester,
        rootStyle: const Style(vars: {Tokens.dividerColor: global}),
        items: [
          MenuItem(title: '复制'),
          MenuItem.divider(),
          MenuItem(title: '分享'),
        ],
        style: style,
      );
      final line = find.descendant(
        of: find.byType(Menu),
        matching: find.byWidgetPredicate((w) => w is Div && w.style?.height == 1),
      );
      return tester.renderObject<RenderDiv>(line).committedResolvedStyle.box.bgColor;
    }

    expect(await divider(), global);
    const panel = Style(vars: {Tokens.dividerColor: local});
    expect(await divider(MenuStyle(style: panel)), local);
    expect(
      await divider(
        MenuStyle(
          style: panel,
          dividerStyle: Style(bgColor: explicit),
        ),
      ),
      explicit,
    );
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.windows}));

  testWidgets('触屏只高亮当前按压行，滑出、取消或停在禁用行都不执行', (tester) async {
    final calls = <String>[];
    await openMenu(
      tester,
      items: [
        MenuItem(title: '搜索', onPressed: () => calls.add('搜索')),
        MenuItem(title: '翻译', onPressed: () => calls.add('翻译')),
        MenuItem.divider(),
        MenuItem(title: '分享', disabled: true, onPressed: () => calls.add('分享')),
      ],
    );
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(background(tester, '搜索'), isNull);
    final first = tester.getCenter(label('搜索'));
    final second = tester.getCenter(label('翻译'));
    final gesture = await tester.startGesture(first);
    await tester.pump();
    final pressed = background(tester, '搜索');
    expect(pressed, isNotNull);
    await gesture.moveTo(second);
    await tester.pump();
    expect(background(tester, '搜索'), isNull);
    expect(background(tester, '翻译'), pressed);
    await gesture.moveTo(tester.getRect(find.byType(Menu)).topCenter - Offset(0, 10));
    await tester.pump();
    expect(background(tester, '翻译'), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    final canceled = await tester.startGesture(first);
    await canceled.moveTo(second);
    await canceled.cancel();
    await tester.pumpAndSettle();
    final disabled = await tester.startGesture(first);
    await disabled.moveTo(second);
    await disabled.moveTo(tester.getCenter(label('分享')));
    await disabled.up();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.byType(Menu), findsOneWidget);

    final select = await tester.startGesture(first);
    await select.moveTo(second);
    expect(calls, isEmpty);
    await select.up();
    await tester.pumpAndSettle();
    expect(calls, ['翻译']);
    expect(find.byType(Menu), findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('长菜单普通拖动只滚动，长按滑到边缘持续滚动并执行松手位置的命令', (tester) async {
    final calls = <int>[];
    await openMenu(
      tester,
      items: List.generate(30, (i) => MenuItem(title: '操作$i', onPressed: () => calls.add(i))),
    );
    final panel = tester.getRect(find.byType(Menu));
    final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    await tester.dragFrom(panel.center, Offset(0, -100));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(calls, isEmpty);
    position.jumpTo(0);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(panel.center);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
    final edge = panel.bottomCenter - Offset(0, 8);
    await drag.moveTo(edge);
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 32));
    }
    expect(position.pixels, greaterThan(42));
    expect(calls, isEmpty);
    final selected = ((edge.dy - panel.top - 4 + position.pixels) / 42).floor();
    await drag.up();
    await tester.pumpAndSettle();
    expect(calls, [selected]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('滑到父命令只在松手时展开，子菜单可以继续滑选', (tester) async {
    final events = <String>[];
    await openMenu(
      tester,
      items: [
        MenuItem(title: '打开', onPressed: () => events.add('打开')),
        MenuItem(
          title: '打开方式',
          children: [
            MenuItem(title: '预览', onPressed: () => events.add('预览')),
            MenuItem(title: '编辑器', onPressed: () => events.add('编辑器')),
          ],
        ),
      ],
    );
    final parent = await tester.startGesture(tester.getCenter(label('打开')));
    await parent.moveTo(tester.getCenter(label('打开方式')));
    await tester.pump();
    expect(find.byType(Menu), findsOneWidget);
    await parent.up();
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
    expect(background(tester, '打开方式'), isNull);
    final child = await tester.startGesture(tester.getCenter(label('预览')));
    await child.moveTo(tester.getCenter(label('编辑器')));
    await child.up();
    await tester.pumpAndSettle();
    expect(events, ['编辑器']);
    expect(find.byType(Menu), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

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
    await tester.tap(label('编辑'));
    await tester.pumpAndSettle();
    final menus = find.byType(Menu);
    expect(menus, findsNWidgets(2));
    expect(background(tester, '编辑'), isNull);
    expect(tester.widget<Menu>(menus.last).style.style?.fontSize, 14);
    // 保留原「编辑」行（含首尾留白），下方是分割线和继承行高的子命令。
    expect(tester.getSize(menus.last).height, (52 + 8) + 1 + (52 + 4));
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
