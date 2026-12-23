import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart' show ElTestApp;

void main() {
  const icon = SizedBox.square(dimension: 16);
  const selectedIcon = SizedBox.square(dimension: 20);
  const items = [
    BottomTabBarItem(icon: icon, selectedIcon: selectedIcon, label: '首页'),
    BottomTabBarItem(icon: null, label: '消息', enabled: false),
    BottomTabBarItem(icon: null, label: '我的'),
  ];
  final buttons = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);

  testWidgets('导航项平分栏宽，底部安全区不接收点击，选中图标由外部下标控制', (tester) async {
    final changes = <int>[];
    Widget page(int index) => Directionality(
      textDirection: .ltr,
      child: MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(bottom: 20)),
        child: Scaffold(
          footer: BottomTabBar(
            selectedIndex: index,
            onChanged: changes.add,
            children: items,
            style: const Style(height: 48, vars: {BottomTabBarItem.$labelStyle: Style(fontSize: 10)}),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(0));
    final rect = tester.getRect(find.byType(BottomTabBar));
    expect(rect.height, 68);
    expect(tester.getSize(buttons.first), Size(rect.width / 3, 48));
    expect(tester.getBottomLeft(buttons.last).dy, rect.bottom - 20);
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '首页');
    expect(tester.renderObject<RenderDiv>(label).committedResolvedStyle.inheritedText.fontSize, 10);
    expect(find.byWidget(selectedIcon), findsOneWidget);
    expect(find.byWidget(icon), findsNothing);
    expect(tester.getSemantics(buttons.first), isSemantics(label: '首页', isSelected: true, hasTapAction: true));
    expect(tester.getSemantics(buttons.at(1)), isSemantics(label: '消息', isEnabled: false, hasTapAction: false));
    await tester.tapAt(rect.bottomLeft + const Offset(40, -5));
    await tester.tap(buttons.at(1), warnIfMissed: false);
    await tester.tap(buttons.last);
    expect(changes, [2]);
    expect(find.byWidget(selectedIcon), findsOneWidget);
    await tester.pumpWidget(page(2));
    expect(find.byWidget(icon), findsOneWidget);
    expect(find.byWidget(selectedIcon), findsNothing);
    expect(tester.getSemantics(buttons.last), isSemantics(label: '我的', isSelected: true));
  });

  testWidgets('键盘跳过禁用项，Enter 和空格复用按钮的激活规则', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Scaffold(
          footer: BottomTabBar(selectedIndex: 0, children: items, onChanged: changes.add),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(changes, [0]);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(changes, [0]);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(changes, [0, 2]);
  });
}
