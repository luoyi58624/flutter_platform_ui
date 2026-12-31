import 'dart:ui' show CheckedState, SemanticsRole;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Widget host(Widget child, {TextDirection direction = .ltr}) => WidgetsApp(
    color: const .new(0xffffffff),
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  );

  const panel = SizedBox(width: 180, height: 100);
  final content = find.byWidget(panel);
  final button = find.byType(AndroidIconButton);
  final menu = find.byType(AndroidMenu);
  Finder mark(bool checked) => find.byWidgetPredicate(
    (w) => w is Icon && w.child == (checked ? Icons.check_box : Icons.check_box_outline_blank),
  );
  Finder label(String text) => find.byWidgetPredicate((w) => w is Text && w.data == text);
  Finder command(String text) => find
      .ancestor(
        of: label(text),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;

  testWidgets('两项顶栏菜单：与原版相同的行高、起边和末端勾选列；RTL 镜像，整行只有一个动作', (t) async {
    for (final direction in TextDirection.values) {
      var choice = 'M2';
      var calls = 0;
      await t.pumpWidget(
        AndroidTestHost.build(
          StatefulBuilder(
            builder: (context, update) => AndroidMoreButton(
              menus: [
                for (final name in ['M2', 'UI'])
                  AndroidMenuItem(
                    title: name,
                    selected: choice == name,
                    onPressed: () {
                      calls++;
                      update(() => choice = name);
                    },
                  ),
              ],
            ),
          ),
          direction: direction,
        ),
      );
      final anchor = t.getRect(button);
      await t.tap(button);
      await t.pumpAndSettle();
      final rect = t.getRect(menu);
      final rtl = direction == .rtl;
      expect(rect.size, const Size(196, 112));
      expect(rect.top, anchor.top);
      expect(rtl ? rect.left : rect.right, rtl ? anchor.left : anchor.right);
      expect(find.byType(AndroidCard), findsNothing);
      expect(find.byType(AndroidCheckbox), findsNothing);
      for (final (title, checked, y) in [('M2', true, 32), ('UI', false, 80)]) {
        final row = command(title);
        final line = t.getRect(row);
        final text = t.getRect(label(title));
        final center = t.getCenter(mark(checked));
        // 触屏将上、下 8 的留白并入首尾命中区，图标与文字仍按 48 的行高居中。
        final touch = defaultTargetPlatform == TargetPlatform.android;
        expect(line.size, Size(196, touch ? 56 : 48));
        expect(center.dy - rect.top, y);
        expect(text.center.dy, center.dy);
        expect(line.center.dy, center.dy + (touch ? (checked ? -4 : 4) : 0));
        expect(rtl ? rect.right - text.right : text.left - rect.left, 16);
        expect(rtl ? center.dx - rect.left : rect.right - center.dx, 40);
        expect(t.widget<Icon>(mark(checked)).size, 24);
        final action = t.widget<Div>(row);
        expect(action.style!.bgColor, isNull);
        expect(action.style!.color, const Color(0xde000000));
        final node = t.getSemantics(row).getSemanticsData();
        expect(node.role, SemanticsRole.menuItemCheckbox);
        expect(node.label, title);
        expect(node.flagsCollection.isChecked, checked ? CheckedState.isTrue : CheckedState.isFalse);
        expect(action.semantics!.properties.selected, isNull);
        expect(action.semantics!.properties.onTap, isNotNull);
      }
      await t.tapAt(t.getCenter(mark(false)));
      await t.pumpAndSettle();
      expect((choice, calls), ('UI', 1));
      expect(menu, findsNothing);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(t.getCenter(mark(true)).dy, t.getCenter(label('UI')).dy);
      await t.tap(label('M2'));
      await t.pumpAndSettle();
      expect((choice, calls), ('M2', 2));
      expect(menu, findsNothing);
    }
  }, variant: TargetPlatformVariant({.android, .windows}));

  testWidgets('空菜单不展开；暗色顶栏保留卡面，禁用项点框不关，普通命令没有空框', (t) async {
    await t.pumpWidget(AndroidTestHost.build(const AndroidMoreButton(menus: [])));
    await t.tap(button);
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    var calls = 0;
    await t.pumpWidget(
      AndroidTestHost.build(
        AndroidMoreButton(
          menus: [
            AndroidMenuItem(title: '禁用', selected: false, disabled: true, onPressed: () => calls++),
            AndroidMenuItem(title: '打开', onPressed: () => calls++),
          ],
        ),
        brightness: .dark,
      ),
    );
    await t.tap(button);
    await t.pumpAndSettle();
    final theme = Div.of(t.element(label('打开')));
    expect(theme.currentBgColor, theme.cardColor);
    expect(theme.currentColor, theme.textColor);
    expect(t.widget<Icon>(mark(false)).color!.a, closeTo(.38, .001));
    expect(t.widget<Div>(command('打开')).semantics!.properties.checked, isNull);
    await t.tapAt(t.getCenter(mark(false)));
    await t.pumpAndSettle();
    expect(menu, findsOneWidget);
    expect(calls, 0);
    await t.tap(label('打开'));
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(calls, 1);
  });

  testWidgets('键盘展开、取消、重开后确认，焦点回到三点按钮', (t) async {
    var calls = 0;
    await t.pumpWidget(
      AndroidTestHost.build(
        AndroidMoreButton(
          menus: [
            const AndroidMenuItem(title: '首项', selected: true, autofocus: true),
            AndroidMenuItem(title: '末项', selected: false, onPressed: () => calls++),
          ],
        ),
      ),
    );
    await t.sendKeyEvent(.tab);
    await t.pumpAndSettle();
    final previous = FocusManager.instance.primaryFocus;
    for (final confirm in [false, true]) {
      await t.sendKeyEvent(.enter);
      await t.pumpAndSettle();
      expect(menu, findsOneWidget);
      await t.sendKeyEvent(.arrowDown);
      await t.pumpAndSettle();
      await t.sendKeyEvent(confirm ? .enter : .escape);
      await t.pumpAndSettle();
      expect(calls, confirm ? 1 : 0);
      expect(menu, findsNothing);
      expect(FocusManager.instance.primaryFocus, same(previous));
    }
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('长标题只限制默认更多菜单，宿主指定的宽度优先', (t) async {
    const title = '很长的标题 / 打开当前项目所在的目录并显示全部文件';
    for (final width in <double?>[null, 318]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(
              vars: {if (width != null) Tokens.menu: MenuStyle(style: .new(width: width))},
            ),
            child: const AndroidMoreButton(menus: [AndroidMenuItem(title: title, selected: true)]),
          ),
        ),
      );
      await t.tap(button);
      await t.pumpAndSettle();
      expect(t.getSize(menu).width, width ?? 280);
      expect(mark(true).hitTestable(), findsOne);
      await t.tapAt(.zero);
      await t.pumpAndSettle();
    }
  });

  testWidgets('暗色宿主局部指定白色菜单时，仍按实际卡面选择黑字，不套用暗色正文', (t) async {
    const white = Color(0xffffffff);
    for (final skin in const [
      MenuStyle(style: .new(bgColor: white)),
      MenuStyle(
        style: .new(onDark: .new(bgColor: white)),
      ),
    ]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(vars: {Tokens.menu: skin}),
            child: const AndroidMoreButton(menus: [AndroidMenuItem(title: '设置', selected: false)]),
          ),
          brightness: .dark,
        ),
      );
      await t.tap(button);
      await t.pumpAndSettle();
      final scope = Div.of(t.element(label('设置')));
      expect(scope.currentBgColor, white);
      expect(scope.currentColor, scope.black);
      await t.tapAt(Offset.zero);
      await t.pumpAndSettle();
    }
  });

  testWidgets('自定义内容的 48 热区不撑高单行，标题沿用菜单字重', (t) async {
    await t.pumpWidget(
      host(
        AndroidMoreButton(
          builder: (_) => const SizedBox(
            width: 196,
            child: AndroidListTile(title: '选项', trailing: AndroidCheckbox.toggle(value: true)),
          ),
        ),
      ),
    );
    await t.tap(button);
    await t.pumpAndSettle();
    final row = find.byType(AndroidListTile);
    final title = find.byWidgetPredicate((w) => w is Div && w.child == '选项');
    expect(t.getSize(row), const Size(196, 48));
    expect(t.getCenter(title).dy, t.getCenter(row).dy);
    expect(Div.of(t.element(title)).textStyle.fontWeight, FontWeight.w500);
  });

  testWidgets('更多菜单沿文字方向的末端对齐，从测量到退场保留同一个内容元素', (tester) async {
    for (final direction in TextDirection.values) {
      final elements = <BuildContext>{};
      await tester.pumpWidget(
        host(
          AndroidMoreButton(
            tooltip: '更多',
            builder: (context) {
              elements.add(context);
              return panel;
            },
          ),
          direction: direction,
        ),
      );
      expect(tester.widget<Tooltip>(find.byType(Tooltip)).message, '更多');
      final anchor = tester.getRect(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      final rect = tester.getRect(content);
      expect(rect.top, anchor.top + 4);
      if (direction == .rtl) {
        expect(rect.left, anchor.left);
      } else {
        expect(rect.right, anchor.right);
      }
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      expect(elements, hasLength(1));
      expect(content, findsNothing);
    }
  });

  testWidgets('长按三点按钮只显示提示，点击才打开菜单', (tester) async {
    await tester.pumpWidget(host(AndroidMoreButton(tooltip: '更多', builder: (_) => panel)));
    final message = find.byWidgetPredicate((w) => w is Div && w.child == '更多');
    await tester.longPress(button);
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(content, findsNothing);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    expect(content, findsOneWidget);
  });

  testWidgets('默认三点按钮通过键盘打开菜单，Escape 关闭', (tester) async {
    await tester.pumpWidget(host(AndroidMoreButton(tooltip: '更多', builder: (_) => panel)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(content, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(content, findsNothing);
  });

  testWidgets('自定义触发区域不插入默认按钮，展开中途关闭时保持已展开的范围并淡出', (tester) async {
    const target = Div(style: .new(width: 48, height: 48, bgColor: .new(0xff333333)));
    await tester.pumpWidget(host(AndroidMoreButton(builder: (_) => panel, child: target)));
    expect(button, findsNothing);
    await tester.tap(find.byWidget(target));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final shadow = find.byWidgetPredicate((widget) {
      if (widget case IgnorePointer(ignoring: true, child: Div(:final style))) {
        return style?.boxShadow?.isNotEmpty ?? false;
      }
      return false;
    });
    final rect = tester.getRect(shadow);
    expect(rect.width, inExclusiveRange(48, 180));
    expect(rect.height, inExclusiveRange(48, 100));
    await tester.tapAt(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getRect(shadow), rect);
    final fade = find.ancestor(
      of: shadow,
      matching: find.byWidgetPredicate((w) => w is Div && w.style?.opacity != null),
    );
    expect(tester.widget<Div>(fade.first).style!.opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(content, findsNothing);
  });
}
