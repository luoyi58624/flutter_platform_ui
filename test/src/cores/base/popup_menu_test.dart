import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

class _Components extends Components {
  @override
  MenuStyleBuilder get menuStyleBuilder => (context) {
    expect(Popup.maybeOf(context), isNotNull);
    return const MenuStyle(itemStyle: Style(minHeight: 46));
  };
}

void main() {
  const target = Div(style: Style(width: 60, height: 40, bgColor: Color(0xffeeeeee)));
  final trigger = find.byWidget(target);
  final panel = find.byType(Menu);
  Finder label(String title) => find.byWidgetPredicate((widget) => widget is Text && widget.data == title);

  testWidgets('点击在目标下方打开，合并预设和局部样式，先执行命令再关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      ElTestApp(
        home: ComponentProvider(
          components: _Components(),
          child: Center(
            child: PopupMenu(
              popupKey: key,
              style: const MenuStyle(style: Style(width: 180)),
              onOpenChanged: (open) => events.add(open ? '打开' : '关闭'),
              menus: [
                MenuItem(
                  title: '复制',
                  onPressed: () {
                    expect(key.currentState!.isOpen, isTrue);
                    events.add('复制');
                  },
                ),
              ],
              child: target,
            ),
          ),
        ),
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final menu = tester.widget<Menu>(panel);
    expect(menu.style.itemStyle?.minHeight, 46);
    expect(menu.style.style?.width, 180);
    expect(key.currentState!.geometry!.panelRect.topCenter, tester.getBottomLeft(trigger) + const Offset(30, 4));
    await tester.tap(label('复制'));
    await tester.pumpAndSettle();
    expect(events, ['打开', '复制', '关闭']);
    expect(panel, findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.windows}));

  testWidgets('空菜单不打开，按需读取菜单项，空回调、Escape 和面板外点击都可关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    var items = const <MenuItem>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(popupKey: key, transition: null, getMenus: () => items, child: target),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(key.currentState!.isOpen, items.isNotEmpty);
    }

    await open();
    expect(panel, findsNothing);
    items = const [MenuItem(title: '查看')];
    await open();
    await tester.tap(label('查看'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await open();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await open();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });

  testWidgets('空触发集合手动开闭，自定义面板优先于菜单项，居中时忽略间距', (tester) async {
    const content = SizedBox(width: 100, height: 50);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            placement: .center,
            triggers: const {},
            transition: const .slide(),
            getMenus: () => fail('自定义内容不应访问菜单项'),
            popupBuilder: (_, child) => Padding(padding: const .all(10), child: child),
            builder: (context) => Button(onTap: (_) => Popup.of(context).close(), child: content),
            child: target,
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(trigger));
    await tester.pump();
    expect(find.byWidget(content), findsNothing);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(key.currentState!.geometry!.panelRect.size, const Size(120, 70));
    expect(tester.getCenter(find.byWidget(content)), tester.getCenter(trigger));
    await tester.tap(find.byType(Button));
    await tester.pumpAndSettle();
    expect(find.byWidget(content), findsNothing);
  });

  testWidgets('底部空间不足时改为向上展开，进场中途关闭只淡出，不缩回', (tester) async {
    const content = SizedBox(width: 180, height: 100);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: const Style(alignment: .bottomCenter),
          child: PopupMenu(popupKey: key, builder: (_) => content, child: target),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final panel = find.byWidget(content);
    double width() => tester.getTopRight(panel).dx - tester.getTopLeft(panel).dx;
    final partial = width();
    expect(partial, inExclusiveRange(36, 180));
    expect(tester.getBottomLeft(panel).dy, closeTo(tester.getTopLeft(trigger).dy - 4, .01));
    key.currentState!.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(width(), closeTo(partial, .01));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });
}
