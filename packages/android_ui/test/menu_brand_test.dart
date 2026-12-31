import 'package:android_ui/src/core.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

/// 用有别于默认 M2 的三个字形验证浮层读取了应用预设。
class _Icons extends AndroidPlatformIcons {
  const _Icons();
  @override
  IconData get check => Icons.done_all;
  @override
  IconData get submenu => Icons.navigate_next;
  @override
  IconData get back => Icons.arrow_back_ios;
}

void main() {
  const target = Div(
    key: ValueKey('target'),
    style: .new(width: 88, height: 48, bgColor: .new(0xffeeeeee)),
  );
  const skin = Style(bgColor: .new(0xff263443), borderRadius: .all(.circular(11)), boxShadow: []);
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

  Widget themed(Widget child) => AndroidTestHost.build(
    child,
    components: const TestIconPreset(_Icons()),
    brightness: .dark,
    direction: .rtl,
    style: const .new(
      vars: {Tokens.menu: MenuStyle(style: skin, itemStyle: .new(fontSize: 17))},
    ),
  );

  for (final source in ['常驻菜单', '右键菜单', '弹出菜单', '更多菜单', '菜单栏']) {
    testWidgets('$source：共享暗色主题、RTL 指示、选中标记和单次波纹，快捷键只执行一次', (tester) async {
      final popup = GlobalKey<PopupState>();
      final bar = GlobalKey<MenuBarState>();
      var copies = 0;
      final items = [...commands, MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => copies++)];
      await tester.pumpWidget(
        themed(switch (source) {
          '常驻菜单' => AndroidMenu(items: items),
          '右键菜单' => AndroidContextMenu(popupKey: popup, menus: items, child: target),
          '弹出菜单' => AndroidPopupMenu(popupKey: popup, menus: items, child: target),
          '更多菜单' => AndroidMoreButton(menus: items, child: target),
          _ => AndroidMenuBar(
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
        AndroidContextMenu(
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

  testWidgets('浮层使用触发位置的整套预设，面板局部主题和显式命令图标仍优先', (tester) async {
    final popup = GlobalKey<PopupState>();
    final preset = TestIconPreset(PlatformIcons.current);
    await tester.pumpWidget(
      AndroidTestHost.build(
        ComponentProvider(
          components: preset,
          child: AndroidContextMenu(
            popupKey: popup,
            menus: commands,
            style: const .new(
              style: .new(borderRadius: .all(.circular(13))),
              selectedIcon: Icons.star,
            ),
            child: target,
          ),
        ),
      ),
    );
    popup.currentState!.open(position: const Offset(20, 40));
    await tester.pumpAndSettle();
    final panel = tester.widget<Menu>(menus);
    expect(panel.style.style!.borderRadius, BorderRadius.circular(13));
    expect(panel.backIcon, preset.icons.back);
    expect(icon(Icons.star), findsOneWidget);
    expect(icon(preset.icons.submenu), findsOneWidget);
    expect(icon('›'), findsNothing);
    expect(icon(Icons.chevron_right), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('显式平台外观保留原紧凑桌面菜单和自定义行装饰', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      themed(
        AndroidContextMenu(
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
    expect(tester.widget<Menu>(menus).style, AndroidMenuStyle.desktop);
    expect(find.byKey(const ValueKey<Object?>('已选')), findsOneWidget);
    expect(tester.getSize(row('已选')).height, 26);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
