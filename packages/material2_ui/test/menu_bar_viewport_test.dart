import 'package:material2_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('窄屏/RTL/双倍字号根项可揭示，暗色面板与安全区/键盘避让，禁用修复焦点', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(240, 740);
    tester.view.padding = FakeViewPadding(top: 20, bottom: 16);
    tester.view.viewInsets = FakeViewPadding(bottom: 180);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey<MenuBarState>();
    final items = [
      for (final title in ['文件', '编辑', '视图', '帮助'])
        M2MenuItem(
          title: title,
          children: [M2MenuItem(title: '执行命令')],
        ),
    ];
    Widget scene({bool disableHelp = false}) => M2TestHost.build(
      SizedBox(
        width: 240,
        child: M2MenuBar(
          key: key,
          themeData: M2MenuBarThemeData(itemStyle: Style(lineHeight: 1.5)),
          items: disableHelp
              ? [...items.take(3), M2MenuItem(title: '帮助', disabled: true, children: items.last.children)]
              : items,
        ),
      ),
      brightness: .dark,
      direction: .rtl,
    );
    Finder root(String title) => find.byWidgetPredicate((w) => w is Div && w.key == ValueKey<Object>(title));
    await tester.pumpWidget(scene());
    key.currentState!.focusItem('文件');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(root('帮助').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, '帮助');
    final menu = tester.widget<Menu>(find.byType(Menu));
    final surface = Div.of(tester.element(find.byType(Menu))).cardColor;
    expect(menu.style.style!.bgColor!.computeLuminance(), greaterThan(surface.computeLuminance()));
    final rect = tester.getRect(find.byType(Menu));
    expect(rect.left, greaterThanOrEqualTo(8));
    expect(rect.right, lessThanOrEqualTo(232));
    expect(rect.top, greaterThanOrEqualTo(28));
    expect(rect.bottom, lessThanOrEqualTo(552));
    await tester.pumpWidget(scene(disableHelp: true));
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    expect(tester.widget<Div>(root('文件')).focusNode!.hasPrimaryFocus, true);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));
}
