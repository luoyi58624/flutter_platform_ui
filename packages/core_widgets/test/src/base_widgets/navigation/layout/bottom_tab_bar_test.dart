import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart' show ElTestApp;

/// 通过平台状态观察已完成语义和事件绑定的节点。
class _Decorated extends BottomTabBar {
  const _Decorated({
    required super.selectedIndex,
    required super.children,
    required super.onChanged,
    super.spacing,
    super.itemStyle,
  });

  @override
  BottomTabBarState createState() => _DecoratedState();
}

class _DecoratedState extends BottomTabBarState {
  @override
  Widget buildItem(Div item) => item.selected ? KeyedSubtree(key: const ValueKey('selected'), child: item) : item;
}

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
          style: const .new(),
          footer: BottomTabBar(
            selectedIndex: index,
            onChanged: changes.add,
            children: items,
            style: const Style(height: 48),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(0));
    final rect = tester.getRect(find.byType(BottomTabBar));
    expect(rect.height, 68);
    final row = find.byWidgetPredicate((w) => w is Div && w.child is Row);
    expect(tester.getRect(row), rect.topLeft & Size(rect.width, 48));
    expect(tester.widget<Div>(row).style?.clipBehavior, Clip.hardEdge);
    expect(tester.widgetList<Div>(buttons).map((item) => item.style?.clipBehavior), everyElement(Clip.none));
    expect(
      tester
          .widget<Div>(find.descendant(of: find.byType(BottomTabBar), matching: find.byType(Div)).first)
          .style
          ?.bgColor,
      isNull,
    );
    expect(tester.widget<Div>(buttons.first).style?.color, const Color(0xff2861dd));
    expect(tester.getSize(buttons.first), Size(rect.width / 3, 48));
    expect(tester.getBottomLeft(buttons.last).dy, rect.bottom - 20);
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

  testWidgets('itemStyle 和 labelStyle 分别控制导航项和标签，响应选中和禁用状态', (tester) async {
    const highlight = Color(0xff02468a);
    await tester.pumpWidget(
      ElTestApp(
        home: Scaffold(
          style: const .new(),
          footer: BottomTabBar(
            selectedIndex: 0,
            children: items,
            onChanged: (_) {},
            itemStyle: const Style(onSelected: Style(bgColor: highlight)),
            labelStyle: const Style(fontSize: 12, onSelected: Style(fontSize: 14), onDisabled: Style(fontSize: 10)),
          ),
        ),
      ),
    );
    ResolvedStyle resolved(Finder finder) => tester.renderObject<RenderDiv>(finder).committedResolvedStyle;
    double? fontSize(String label) =>
        resolved(find.byWidgetPredicate((w) => w is Div && w.child == label)).textStyle.fontSize;
    expect(resolved(buttons.first).box.bgColor, highlight);
    expect(tester.widget<Div>(buttons.first).style?.color, isNull);
    expect(tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.child == '首页')).style?.maxLines, isNull);
    expect(resolved(buttons.last).box.bgColor, isNull);
    expect(fontSize('首页'), 14);
    expect(fontSize('消息'), 10);
    expect(fontSize('我的'), 12);
  });

  testWidgets('平台状态收到当前状态的配色，图标默认跟随文字色', (tester) async {
    const selectedKey = ValueKey('selected');
    const active = Color(0xff243abc);
    const inactive = Color(0xff626262);
    const disabledIcon = Color(0xffcccccc);
    final changes = <int>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Scaffold(
          style: const .new(),
          footer: _Decorated(
            selectedIndex: 0,
            children: items,
            onChanged: changes.add,
            spacing: 5,
            itemStyle: const Style(
              color: inactive,
              onSelected: Style(color: active),
              onDisabled: Style(iconColor: disabledIcon),
            ),
          ),
        ),
      ),
    );
    expect(find.descendant(of: find.byKey(selectedKey), matching: buttons), findsOneWidget);
    final styles = tester.widgetList<Div>(buttons).map((item) => item.style!);
    expect(styles.map((style) => style.color), [active, inactive, inactive]);
    expect(styles.map((style) => style.iconColor), [active, disabledIcon, inactive]);
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '首页');
    expect(tester.getTopLeft(label).dy - tester.getBottomLeft(find.byWidget(selectedIcon)).dy, 5);
    expect(tester.widget<Div>(buttons.at(1)).disabled, isTrue);
    await tester.tap(buttons.last);
    expect(changes, [2]);
  });

  testWidgets('子内容阻止默认动作时不切换导航项', (tester) async {
    final changes = <int>[];
    final child = Div(
      event: Event(onTap: (event) => event.preventDefault()),
      child: const SizedBox.square(dimension: 24),
    );
    await tester.pumpWidget(
      ElTestApp(
        home: Scaffold(
          style: const .new(),
          footer: BottomTabBar(
            selectedIndex: 0,
            children: [
              items.first,
              BottomTabBarItem(icon: child, label: null),
            ],
            onChanged: changes.add,
          ),
        ),
      ),
    );
    await tester.tap(find.byWidget(child));
    expect(changes, isEmpty);
    await tester.tapAt(tester.getTopLeft(buttons.last) + const Offset(4, 4));
    expect(changes, [1]);
  });

  testWidgets('键盘跳过禁用项，Enter 和空格复用按钮的激活规则', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Scaffold(
          style: const .new(),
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
