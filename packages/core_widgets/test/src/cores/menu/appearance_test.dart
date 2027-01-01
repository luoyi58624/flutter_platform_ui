import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/base_widgets.dart' show Components, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

/// 模拟品牌只提供样式与行装饰，不触碰菜单自己的状态或事件。
class const _Preset({final bool desktop = true}) extends Components {
  @override
  MenuState createMenuState() => _MenuState();
}

class _MenuState extends MenuState {
  @override
  bool get desktop => (Components.instance as _Preset).desktop;

  @override
  Style buildItemStyle(BuildContext context, MenuItem item, MenuStyle style) => item.isGroup
      ? Style(minHeight: 32, padding: .symmetric(horizontal: 10), fontSize: 12)
      : item.isDivider
      ? Style(height: 3, margin: .symmetric(vertical: 5))
      : Style(
          minHeight: 44,
          color: Div.of(context).getVar<Color>(#rowInk),
          padding: .symmetric(horizontal: 8),
          onSelected: Style(bgColor: Color(0xff123456)),
        );

  @override
  Widget decorateItem(MenuItem item, Div row) {
    assert(!item.isDivider && !item.isGroup);
    return KeyedSubtree(key: ValueKey('decorated:${item.title}'), child: row);
  }
}

void main() {
  setUp(() {
    final original = Components.instance;
    addTearDown(() => Components.instance = original);
    Components.instance = _Preset();
  });
  Finder label(String title) => find.byWidgetPredicate((w) => w is Text && w.data == title);
  Finder row(String title) => find
      .ancestor(
        of: label(title),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;

  Widget host(List<MenuItem> items, {bool desktop = true, MenuStyle? style, VoidCallback? close}) {
    Components.instance = _Preset(desktop: desktop);
    return ElTestApp(
      home: Center(
        child: Menu(
          items: items,
          onClose: close,
          style:
              style ??
              MenuStyle(
                style: Style(width: 224, padding: .symmetric(vertical: 8)),
                itemStyle: Style(),
              ),
        ),
      ),
    );
  }

  testWidgets('分组和分隔不装饰，业务选中独立于展开；品牌、共享与实例样式按层覆盖', (tester) async {
    await tester.pumpWidget(
      host([
        MenuItem.group(title: '文件'),
        MenuItem(title: '当前', selected: true, style: Style(minHeight: 50)),
        MenuItem.divider(),
        MenuItem(title: '禁用', disabled: true),
      ]),
    );
    expect(tester.getSize(find.byType(Menu)).height, 32 + 50 + 13 + 44 + 16);
    expect(tester.widget<Div>(row('当前')).selected, isTrue);
    expect(tester.widget<Div>(row('当前')).semantics!.properties.selected, isTrue);
    expect(tester.getSize(row('当前')).height, 50);
    expect(find.byKey(ValueKey('decorated:文件')), findsNothing);
    expect(find.byKey(ValueKey('decorated:当前')), findsOneWidget);
    final style = MenuStyle(groupStyle: Style(fontSize: 13), trailingGap: 6, selectedIcon: const IconData(0xe000));
    expect(style.merge(MenuStyle(groupStyle: Style(minHeight: 36))).groupStyle!.fontSize, 13);
    expect(style.copyWith(trailingGap: 12).trailingGap, 12);
  });

  testWidgets('键盘跳过分组和禁用项，选中标记不改变快捷键与先命令后关闭顺序', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      host([
        MenuItem.group(title: '编辑'),
        MenuItem(
          title: '复制',
          selected: true,
          autofocus: true,
          shortcut: Shortcut.copy,
          onPressed: () => log.add('copy'),
        ),
        MenuItem(title: '不可用', disabled: true),
        MenuItem(title: '粘贴', onPressed: () => log.add('paste')),
      ], close: () => log.add('close')),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus!;
    expect(focused.context!.findRenderObject(), tester.renderObject(row('粘贴')));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(log, ['copy', 'close']);
  });

  testWidgets('触屏子菜单继承样式和装饰，移交父行的返回首行仍可关闭', (tester) async {
    await tester.pumpWidget(
      host([
        MenuItem(
          title: '更多',
          children: [
            MenuItem.group(title: '子命令'),
            MenuItem(title: '选项', selected: true),
          ],
        ),
      ], desktop: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(label('更多'));
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
    expect(find.byKey(ValueKey('decorated:选项')), findsOneWidget);
    expect(tester.widget<Div>(row('选项')).selected, isTrue);
    await tester.tap(label('更多').last);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('品牌可区分普通命令和显式未选；行尾标记只绘制，整行处理语义和激活', (t) async {
    var calls = 0;
    final items = [
      const MenuItem(title: '普通'),
      MenuItem(title: '候选', selected: false, onPressed: () => calls++),
      const MenuItem(title: '选中', selected: true, disabled: true),
      const MenuItem(title: '业务', selected: true, trailing: 'T'),
      const MenuItem(
        title: '分支',
        selected: true,
        children: [.new(title: '叶子')],
      ),
    ];
    Widget mark(BuildContext context, bool checked, bool disabled) =>
        SizedBox.square(key: ValueKey((checked, disabled)), dimension: 18);
    final skin = MenuStyle(
      style: const .new(width: 200),
      trailingPolicy: .none,
      trailingStyle: const .new(width: 20),
      checkIndicator: (width: 48, build: mark),
    );
    final empty = find.byKey(const ValueKey((false, false)));
    final checked = find.byKey(const ValueKey((true, true)));
    for (final desktop in [true, false]) {
      await t.pumpWidget(host(items, style: skin, desktop: desktop));
      await t.pumpAndSettle();
      expect(items.first.selected, isFalse);
      expect(empty, findsOneWidget);
      expect(checked, findsOneWidget);
      expect(t.getRect(row('候选')).right - t.getCenter(empty).dx, 32);
      expect(t.getCenter(empty).dx, t.getCenter(checked).dx);
      final ordinary = t.widget<Div>(row('普通')).semantics!.properties;
      final option = t.widget<Div>(row('候选')).semantics!.properties;
      final locked = t.widget<Div>(row('选中')).semantics!.properties;
      expect(ordinary.role, SemanticsRole.menuItem);
      expect(ordinary.checked, isNull);
      expect(option.role, SemanticsRole.menuItemCheckbox);
      expect(option.checked, isFalse);
      expect(locked.checked, isTrue);
      expect(locked.onTap, isNull);
      expect(t.widget<Div>(row('业务')).semantics!.properties.selected, isTrue);
      expect(t.widget<Div>(row('分支')).semantics!.properties.expanded, isFalse);
      await t.tapAt(t.getCenter(empty));
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(checked));
      await t.pumpAndSettle();
      expect(calls, desktop ? 1 : 2);
    }
    for (final style in [
      skin.copyWith(checkIndicator: null),
      skin.copyWith(selectedIcon: '✓'),
      skin.merge(const .new(trailingPolicy: .hidden)),
    ]) {
      await t.pumpWidget(host(items, style: style));
      await t.pumpAndSettle();
      expect(empty, findsNothing);
      expect(checked, findsNothing);
      expect(t.widget<Div>(row('选中')).semantics!.properties.selected, isTrue);
    }
  });

  testWidgets('勾选列参与内容测宽，逐行和统一占位不会挤占无关标题', (t) async {
    final skin = MenuStyle(
      trailingGap: 12,
      trailingStyle: const .new(width: 20),
      checkIndicator: (width: 48, build: (_, _, _) => const SizedBox.square(dimension: 18)),
    );
    for (final policy in const <MenuSlotPolicy>[.none, .auto]) {
      await t.pumpWidget(
        host(const [
          .new(title: 'A', selected: false),
          .new(title: 'B'),
        ], style: skin.merge(.new(trailingPolicy: policy))),
      );
      await t.pumpAndSettle();
      double width(String value) =>
          t.getSize(find.descendant(of: row(value), matching: find.byKey(const ValueKey('menu-title')))).width;
      expect(width('A'), greaterThan(0));
      expect(t.getSize(find.byType(Menu)).width, width('A') + 16 + 12 + 48);
      expect(width('B') - width('A'), policy == .auto ? 0 : 60);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('只有分组标题的自适应菜单仍按正文和内边距测宽且没有操作焦点', (tester) async {
    await tester.pumpWidget(host([MenuItem.group(title: '分组标题')], style: MenuStyle(itemStyle: Style())));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Menu)).width, greaterThan(20));
    expect(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.header == true), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Div && w.event?.onTap != null), findsNothing);
  });

  testWidgets('快捷键可随命令状态换色，显式槽位配色始终优先', (tester) async {
    const hint = Color(0xff63636a);
    const muted = Color(0xff999999);
    const override = Color(0xff0054ac);
    final key = find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label);
    for (final disabled in [false, true]) {
      for (final custom in [false, true]) {
        await tester.pumpWidget(
          host(
            [MenuItem(title: '复制', shortcut: Shortcut.copy, disabled: disabled)],
            style: MenuStyle(
              itemStyle: const .new(
                vars: {Tokens.menuShortcutColor: hint},
                onDisabled: .new(vars: {Tokens.menuShortcutColor: muted}),
              ),
              shortcutStyle: .new(fontSize: 12, color: custom ? override : null),
            ),
          ),
        );
        expect(tester.widget<Div>(key).style!.color, custom ? override : (disabled ? muted : hint));
      }
    }
  });

  testWidgets('行外观构建器读取面板内部的配色，而不是页面外部的变量', (tester) async {
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Menu(
            items: [MenuItem(title: '局部配色')],
            style: MenuStyle(
              style: Style(width: 180, vars: {#rowInk: Color(0xffabcdef)}),
              itemStyle: Style(),
            ),
          ),
        ),
      ),
    );
    expect(tester.widget<Div>(row('局部配色')).style!.color, Color(0xffabcdef));
  });
}
