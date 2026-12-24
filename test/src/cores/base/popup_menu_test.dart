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

class _TransitionComponents extends Components {
  const _TransitionComponents(this.popupMenuTransitionBuilder);

  @override
  final PopupMenuTransitionBuilder? popupMenuTransitionBuilder;
}

void main() {
  const target = Div(style: Style(width: 60, height: 40, bgColor: Color(0xffeeeeee)));
  final trigger = find.byWidget(target);
  final panel = find.byType(Menu);
  Finder label(String title) => find.byWidgetPredicate((widget) => widget is Text && widget.data == title);

  testWidgets('品牌数据构建器不绕过空菜单门禁，动态数据仍在打开时读取', (tester) async {
    var items = <MenuItem>[];
    final key = GlobalKey<PopupState>();
    var builds = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            getMenus: () => items,
            menuBuilder: (context, data) {
              builds++;
              return Menu(items: data, onClose: Popup.of(context).close);
            },
            child: target,
          ),
        ),
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(builds, 0);
    items = [MenuItem(title: '动态命令')];
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(label('动态命令'), findsOneWidget);
    expect(builds, greaterThan(0));
    await tester.tap(label('动态命令'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('已有控件持焦时，自定义内容也接管 Escape，关闭归还原焦点', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: PopupMenu(
            popupKey: key,
            builder: (_) => SizedBox(width: 100, height: 60),
            child: Focus(focusNode: focus, autofocus: true, child: target),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
  });

  testWidgets('弹出菜单过渡按实例、局部预设、全局默认的顺序解析，允许关闭动画', (tester) async {
    final original = PopupMenu.defaultTransitionBuilder;
    addTearDown(() => PopupMenu.defaultTransitionBuilder = original);
    Future<PopupTransition?> resolve({Components components = const Components(), PopupTransition? transition}) async {
      await tester.pumpWidget(
        ElTestApp(
          home: ComponentProvider(
            components: components,
            child: PopupMenu(transition: transition, child: target),
          ),
        ),
      );
      return tester.widget<Popup>(find.byType(Popup)).transition;
    }

    expect((await resolve())?.duration, const Duration(milliseconds: 300));
    const global = PopupTransition.slide();
    const local = PopupTransition.expand();
    PopupMenu.defaultTransitionBuilder = (_) => global;
    expect(await resolve(), same(global));
    var calls = 0;
    final preset = _TransitionComponents((context) {
      calls++;
      expect(context.widget, isA<PopupMenu>());
      return local;
    });
    expect(await resolve(components: preset), same(local));
    expect(await resolve(components: preset, transition: global), same(global));
    expect(calls, 1);
    expect(await resolve(components: const _TransitionComponents(null)), isNull);
    expect(await resolve(components: _TransitionComponents((_) => null)), isNull);
    PopupMenu.defaultTransitionBuilder = null;
    expect(await resolve(), isNull);
  });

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
          child: PopupMenu(popupKey: key, getMenus: () => items, child: target),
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
