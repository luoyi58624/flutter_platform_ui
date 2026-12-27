import 'package:material2_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/host.dart';

void main() {
  Finder label(String title) => find.byWidgetPredicate((w) => w is Text && w.data == title);
  Finder row(String title) => find
      .ancestor(
        of: label(title),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;
  Finder waves() => find.byWidgetPredicate((w) => w is Div && w.style?.animation?.isNotEmpty == true);

  Widget host(List<MenuItem> items, {Style? style, TextDirection direction = .ltr}) => M2TestHost.build(
    Div(
      style: style,
      child: Menu(
        itemBuilder: M2MenuItem.decorate,
        itemStyleBuilder: M2MenuItem.styleFor,
        style: MenuStyle(
          style: Style(width: 224, padding: .symmetric(vertical: 8)),
          itemStyle: Style(),
          leadingStyle: Style(width: 24),
          selectedIcon: Icons.check,
          leadingGap: 12,
        ),
        items: items,
      ),
    ),
    direction: direction,
  );

  testWidgets('普通行 48 高、16 字号；分组 40 高，分隔线 1 高/上下 8，选中和禁用正确', (tester) async {
    await tester.pumpWidget(
      host([
        M2MenuItem.group(title: '文件'),
        M2MenuItem(title: '选中', selected: true),
        M2MenuItem.divider(),
        M2MenuItem(title: '禁用', disabled: true),
      ]),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(row('选中')).height, 48);
    final style = tester.widget<Div>(row('选中')).style!;
    final vars = Div.of(tester.element(label('选中')));
    expect(style.fontSize, 16);
    expect(style.color, vars.secondary);
    expect(style.bgColor, vars.secondary.withValues(alpha: .08));
    expect(style.onHover!.bgColor, vars.secondary.withValues(alpha: .12));
    expect(style.onFocusVisible!.bgColor, vars.secondary.withValues(alpha: .16));
    expect(style.onTap?.bgColor, isNull);
    expect(tester.getSize(find.byType(Menu)).height, 40 + 48 + 17 + 48 + 16);
    expect(tester.widget<Div>(row('禁用')).style!.onDisabled!.color, Color(0xff242424).withValues(alpha: .38));
    expect(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.header == true), findsOneWidget);
  });

  testWidgets('行内波纹只有一份，键盘与点击各执行一次，禁用不产生波纹或命令', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host([
        M2MenuItem(title: '命令', autofocus: true, onPressed: () => calls++),
        M2MenuItem(title: '禁用', disabled: true, onPressed: () => calls += 10),
      ]),
    );
    await tester.pumpAndSettle();
    final press = await tester.startGesture(tester.getCenter(row('命令')));
    await tester.pump(Duration(milliseconds: 60));
    expect(waves(), findsNWidgets(2));
    await press.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, 2);
    final disabled = await tester.startGesture(tester.getCenter(row('禁用')));
    await tester.pump(Duration(milliseconds: 60));
    expect(waves(), findsNothing);
    await disabled.up();
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('主题逐槽合并、单项覆盖优先，RTL 勾选前缀仍与标题共用行', (tester) async {
    await tester.pumpWidget(
      host(
        [
          M2MenuItem(
            title: '自定义',
            selected: true,
            style: Style(
              minHeight: 60,
              vars: {M2MenuItemThemeData: M2MenuItemThemeData(itemStyle: Style(fontSize: 18))},
            ),
          ),
        ],
        direction: .rtl,
        style: Style(
          vars: {M2MenuItemThemeData: M2MenuItemThemeData(itemStyle: Style(padding: .symmetric(horizontal: 20)))},
        ),
      ),
    );
    final style = tester.widget<Div>(row('自定义')).style!;
    expect(style.minHeight, 76, reason: '触屏首尾行额外承接菜单上下各 8 像素留白');
    expect(style.fontSize, 18);
    expect(style.padding, EdgeInsets.symmetric(horizontal: 20, vertical: 8));
    final check = find.byWidgetPredicate((w) => w is Div && w.child == Icons.check);
    expect(tester.getCenter(check).dx, greaterThan(tester.getCenter(label('自定义')).dx));
  });
}
