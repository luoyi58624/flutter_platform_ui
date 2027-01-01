import 'dart:ui' show SemanticsRole;

import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder root(String title) => find.byWidgetPredicate((w) => w is Div && w.key == ValueKey<Object>(title));

  testWidgets('根项 48 高/16 留白/14 中字，展开主色与 M2 命令面板，读屏菜单栏角色', (tester) async {
    final key = GlobalKey<MenuBarState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        MenuBar(
          key: key,
          items: [
            MenuItem(
              title: '文件',
              children: [MenuItem(title: '新建')],
            ),
            MenuItem(title: '不可用', disabled: true),
          ],
        ),
      ),
    );
    final semantics = tester.ensureSemantics();
    expect(tester.getSize(root('文件')).height, 48);
    var style = tester.widget<Div>(root('文件')).style!;
    expect(style.onTap?.bgColor, isNull);
    expect(
      (style.fontSize, style.fontWeight, style.padding),
      (14, FontWeight.w500, EdgeInsets.symmetric(horizontal: 16)),
    );
    expect(tester.widget<Div>(root('不可用')).semantics!.properties.onTap, isNull);
    final bar = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.role == SemanticsRole.menuBar);
    expect(tester.getSemantics(bar).role, SemanticsRole.menuBar);
    await tester.tap(root('文件'));
    await tester.pumpAndSettle();
    style = tester.widget<Div>(root('文件')).style!;
    final vars = Div.of(tester.element(root('文件')));
    expect(style.color, vars.primary);
    expect(style.bgColor, vars.primary.withValues(alpha: .08));
    expect(tester.widget<Div>(root('文件')).semantics!.properties.expanded, true);
    expect(tester.getSize(find.byType(Menu)).width, 196);
    expect(
      tester.widget<Div>(find.descendant(of: find.byType(Menu), matching: find.byType(Div)).first).style!.boxShadow,
      AndroidShadow.menu,
    );
    await tester.tapAt(Offset(5, 5));
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    semantics.dispose();
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('复用多层菜单的方向键与关闭顺序，命令只执行一次并回到根项', (tester) async {
    final key = GlobalKey<MenuBarState>();
    var exports = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        MenuBar(
          key: key,
          items: [
            MenuItem(
              title: '文件',
              children: [
                MenuItem(title: '新建'),
                MenuItem(
                  title: '导出',
                  children: [MenuItem(title: 'PDF', onPressed: () => exports++)],
                ),
              ],
            ),
          ],
        ),
      ),
    );
    key.currentState!.focusItem('文件');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsOneWidget);
    expect(key.currentState!.openedKey, '文件');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(exports, 1);
    expect(key.currentState!.openedKey, isNull);
    expect(tester.widget<Div>(root('文件')).focusNode!.hasPrimaryFocus, true);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));
}
