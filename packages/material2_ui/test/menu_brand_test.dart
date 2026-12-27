import 'package:material2_ui/src/core.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/host.dart';

/// 用有别于默认 M2 的三个字形验证浮层确实读取当前子树预设。
class _Icons extends M2PlatformIcons {
  const _Icons();
  @override
  IconData get check => Icons.done_all;
  @override
  IconData get submenu => Icons.navigate_next;
  @override
  IconData get back => Icons.arrow_back_ios;
}

class _Preset extends M2Components {
  const _Preset();
  @override
  PlatformIcons get icons => const _Icons();
}

class _NoIcons extends Components {
  const _NoIcons();
  @override
  PlatformIcons? get icons => null;
}

void main() {
  const target = Div(
    key: ValueKey('target'),
    style: Style(width: 88, height: 48, bgColor: Color(0xffeeeeee)),
  );
  const skin = M2MenuThemeData(bgColor: Color(0xff263443), rounded: 11, elevation: 0);
  const commands = [
    MenuItem(title: '已选', selected: true),
    MenuItem(title: '禁用', disabled: true),
    MenuItem(
      title: '更多',
      children: [MenuItem(title: '详情')],
    ),
  ];
  final menus = find.byType(Menu);
  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);
  Finder icon(Object glyph) => find.byWidgetPredicate((w) => w is Div && w.child == glyph);
  Finder row(String title) => find
      .ancestor(
        of: label(title),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;
  final waves = find.byWidgetPredicate(
    (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
  );

  Widget themed(Widget child) => M2TestHost.build(
    Directionality(
      textDirection: .rtl,
      child: ComponentProvider(
        components: const _Preset(),
        style: const Style(
          vars: {
            M2MenuThemeData: skin,
            M2MenuItemThemeData: M2MenuItemThemeData(itemStyle: Style(fontSize: 17)),
          },
        ),
        child: Center(child: child),
      ),
    ),
    brightness: .dark,
  );

  for (final source in ['常驻菜单', '右键菜单', '弹出菜单', '更多菜单', '菜单栏']) {
    testWidgets('$source：共享暗色主题、RTL 指示、选中标记和单次波纹，快捷键只执行一次', (tester) async {
      final popup = GlobalKey<PopupState>();
      final bar = GlobalKey<MenuBarState>();
      var copies = 0;
      final items = [...commands, MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => copies++)];
      await tester.pumpWidget(
        themed(switch (source) {
          '常驻菜单' => M2Menu(items: items),
          '右键菜单' => M2ContextMenu(popupKey: popup, menus: items, child: target),
          '弹出菜单' => M2PopupMenu(popupKey: popup, menus: items, child: target),
          '更多菜单' => M2MoreButton(menus: items, child: target),
          _ => M2MenuBar(
            key: bar,
            items: [MenuItem(title: '文件', children: items)],
          ),
        }),
      );
      if (source == '右键菜单') {
        await tester.tap(
          find.byKey(const ValueKey('target')),
          buttons: kSecondaryMouseButton,
          kind: PointerDeviceKind.mouse,
        );
      } else if (source == '弹出菜单' || source == '更多菜单') {
        await tester.tap(find.byKey(const ValueKey('target')));
      } else if (source == '菜单栏') {
        bar.currentState!.open('文件');
      }
      await tester.pumpAndSettle();
      final menu = tester.widget<Menu>(menus);
      final surface = menu.style.style!;
      expect(surface.bgColor, skin.bgColor);
      expect(surface.color, const Color(0xffffffff));
      expect(surface.borderRadius, BorderRadius.circular(11));
      expect(surface.boxShadow, isEmpty);
      expect(surface.direction, TextDirection.rtl);
      expect(menu.backIcon, Icons.arrow_back_ios);
      expect(tester.widget<Div>(row('禁用')).semantics!.properties.onTap, isNull);
      expect(tester.widget<Div>(row('已选')).semantics!.properties.selected, isTrue);
      expect(tester.widget<Div>(row('已选')).style!.fontSize, 17);
      expect(tester.getSize(row('已选')).height, 48);
      expect(tester.getCenter(icon(Icons.done_all)).dx, greaterThan(tester.getCenter(label('已选')).dx));
      expect(tester.getCenter(icon(Icons.navigate_next)).dx, lessThan(tester.getCenter(label('更多')).dx));
      expect(icon(Shortcut.copy.label), findsOneWidget);
      final press = await tester.startGesture(tester.getCenter(row('复制')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(waves, findsOneWidget);
      await press.cancel();
      await tester.pumpAndSettle();
      expect(copies, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(copies, 1);
      expect(menus, source == '常驻菜单' ? findsOneWidget : findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }

  testWidgets('默认长按面板能滑选、展开和返回；子层继承勾选与返回图标、样式和命令关闭', (tester) async {
    var hits = 0;
    await tester.pumpWidget(
      themed(
        M2ContextMenu(
          menus: [
            const MenuItem(title: '保留'),
            MenuItem(
              title: '排序',
              children: [
                const MenuItem(title: '名称', selected: true),
                MenuItem(title: '时间', onPressed: () => hits++),
              ],
            ),
          ],
          child: target,
        ),
      ),
    );
    await tester.longPress(find.byKey(const ValueKey('target')));
    await tester.pumpAndSettle();
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    expect(menus, findsNWidgets(2));
    expect(tester.widget<Menu>(menus.last).style.style!.bgColor, skin.bgColor);
    expect(icon(Icons.arrow_back_ios), findsOneWidget);
    expect(icon(Icons.done_all), findsOneWidget);
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    final press = await tester.startGesture(tester.getCenter(label('名称')));
    await tester.pump(const Duration(milliseconds: 120));
    await press.moveTo(tester.getCenter(label('时间')));
    await tester.pump();
    await press.up();
    await tester.pumpAndSettle();
    expect(hits, 1);
    expect(menus, findsNothing);
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('显式关闭图标时不回退为字符；面板局部主题和显式命令图标仍可覆盖', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      M2TestHost.build(
        ComponentProvider(
          components: const _NoIcons(),
          child: M2ContextMenu(
            popupKey: popup,
            menus: commands,
            themeData: const M2MenuThemeData(rounded: 13),
            style: const MenuStyle(selectedIcon: Icons.star),
            child: target,
          ),
        ),
      ),
    );
    popup.currentState!.open(position: const Offset(20, 40));
    await tester.pumpAndSettle();
    final panel = tester.widget<Menu>(menus);
    expect(panel.style.style!.borderRadius, BorderRadius.circular(13));
    expect(panel.backIcon, isNull);
    expect(icon(Icons.star), findsOneWidget);
    expect(icon('›'), findsNothing);
    expect(icon(Icons.chevron_right), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('显式平台外观保留原紧凑桌面菜单和自定义行装饰', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      themed(
        M2ContextMenu(
          popupKey: popup,
          usePlatformStyle: true,
          menus: commands,
          itemBuilder: (_, item, row) => KeyedSubtree(key: ValueKey(item.title), child: row),
          child: target,
        ),
      ),
    );
    popup.currentState!.open(position: const Offset(20, 40));
    await tester.pumpAndSettle();
    expect(tester.widget<Menu>(menus).style, MaterialMenuStyle.desktop);
    expect(find.byKey(const ValueKey<Object?>('已选')), findsOneWidget);
    expect(tester.getSize(row('已选')).height, 26);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
