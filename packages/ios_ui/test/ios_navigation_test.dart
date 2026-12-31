import 'package:core_widgets/base_widgets.dart' show AppBar, BottomTabBar, Button, Scaffold;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {CupertinoVersion version = .ios26, EdgeInsets padding = .zero}) {
    Components.instance = CupertinoComponents(version: version);
    return App(
      child: WidgetsApp(
        color: const .new(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (context, navigator) => MediaQuery(
          data: MediaQuery.of(context).copyWith(padding: padding),
          child: navigator!,
        ),
        home: child,
      ),
    );
  }

  Finder label(String s) => find.byWidgetPredicate((w) => w is Div && w.child == s);
  Finder button(String name) => find.byWidgetPredicate((w) => w is Button && w.semanticLabel == name);

  testWidgets('iOS 26 的返回按钮和自定义前置按钮均保留圆形，不被 56 点导航栏拉长', (tester) async {
    const first = Scaffold(
      appBar: CupertinoNavigationBar(
        leading: CupertinoNavigationBarBackButton(semanticLabel: '退出'),
        middle: '列表',
      ),
    );
    await tester.pumpWidget(host(first));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    for (final name in ['退出', '返回', '关闭']) {
      if (name != '退出') {
        nav.push<void>(
          CupertinoPageRoute(
            fullscreenDialog: name == '关闭',
            builder: (_) => const Scaffold(appBar: CupertinoNavigationBar(middle: '详情')),
          ),
        );
        await tester.pumpAndSettle();
      }
      final slot = tester.getRect(find.byType(AppBar));
      final rect = tester.getRect(button(name));
      expect(slot.height, 56);
      expect(rect.size, const Size.square(44));
      expect(rect.center.dy, slot.center.dy);
      if (name != '退出') {
        await tester.tap(button(name));
        await tester.pumpAndSettle();
      }
    }
    expect(nav.canPop(), isFalse);
  });

  testWidgets('导航栏消费顶部安全区，子路由自动返回，全屏路由可关闭', (tester) async {
    const home = Scaffold(appBar: CupertinoNavigationBar(middle: '首页'));
    await tester.pumpWidget(host(home, version: .ios18, padding: const .only(top: 24)));
    await tester.pumpAndSettle();
    expect(button('返回'), findsNothing);
    expect(tester.getSize(find.byType(AppBar)).height, 68);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final fullscreen in [false, true]) {
      navigator.push<void>(
        PageRouteBuilder(
          fullscreenDialog: fullscreen,
          pageBuilder: (_, _, _) => const Scaffold(appBar: CupertinoNavigationBar(middle: '详情')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(button(fullscreen ? '关闭' : '返回'));
      await tester.pumpAndSettle();
      expect(label('首页'), findsOneWidget);
      expect(navigator.canPop(), isFalse);
    }
  });

  testWidgets('标签栏只通知可用项，外部控制选中页，玻璃底栏为底部手势区留空', (tester) async {
    final selected = ValueNotifier(0);
    addTearDown(selected.dispose);
    final page = ValueListenableBuilder(
      valueListenable: selected,
      builder: (_, index, _) => Scaffold(
        footer: CupertinoTabBar(
          currentIndex: index,
          onTap: (i) => selected.value = i,
          items: const [
            .new(icon: null, label: '列表'),
            .new(icon: null, label: '禁用', enabled: false),
            .new(icon: null, label: '收藏'),
          ],
        ),
      ),
    );
    final bar = find.byType(BottomTabBar);
    await tester.pumpWidget(host(page, padding: const .only(bottom: 23)));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(bar).dy, 577);
    await tester.tap(label('禁用'), warnIfMissed: false);
    expect(selected.value, 0);
    Future<void> mouseAcross(String from, String to) async {
      final start = tester.getCenter(label(from));
      await tester.dragFrom(start, tester.getCenter(label(to)) - start, kind: .mouse);
      await tester.pumpAndSettle();
    }

    await mouseAcross('列表', '收藏');
    expect(selected.value, 0);
    await tester.tap(label('收藏'), kind: .mouse);
    await tester.pumpAndSettle();
    expect(selected.value, 2);
    await tester.pumpWidget(host(page, version: .ios18, padding: const .only(bottom: 23)));
    await tester.pumpAndSettle();
    expect(tester.widget<BottomTabBar>(bar).selectedIndex, 2);
    expect(tester.getSize(bar).height, 72);
    await mouseAcross('收藏', '列表');
    expect(selected.value, 2);
    final drag = await tester.startGesture(tester.getCenter(label('收藏')));
    await drag.moveTo(tester.getCenter(label('列表')).translate(0, -135));
    await tester.pumpAndSettle();
    expect(selected.value, 2);
    await drag.up();
    await tester.pumpAndSettle();
    expect(selected.value, 0);
  });

  testWidgets('菜单捕获当前预设，点击可用项后返回业务值，取消和遮罩均不触发操作', (tester) async {
    final results = <int?>[];
    final page = Builder(
      builder: (context) => Center(
        child: Button(
          onTap: (_) async {
            final result = await CupertinoActionSheet.show<int>(
              context,
              title: '选择操作',
              message: '说明',
              actions: const [
                .new(value: 1, child: '保留', isDefaultAction: true),
                .new(value: 2, child: '移动', disabled: true),
                .new(value: 3, child: '删除', isDestructiveAction: true),
              ],
            );
            results.add(result);
          },
          child: '打开',
        ),
      ),
    );
    await tester.pumpWidget(host(page));
    final sheet = find.byType(CupertinoActionSheet<int>);
    for (final action in ['删除', '取消', '遮罩']) {
      await tester.tap(label('打开'));
      await tester.pumpAndSettle();
      expect(CupertinoComponents.of(tester.element(sheet)).version, CupertinoVersion.ios26);
      await tester.tap(label('移动'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      if (action == '遮罩') {
        await tester.tapAt(const .new(8, 8));
      } else {
        await tester.tap(label(action));
      }
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    }
    expect(results, [3, null, null]);
  });

  testWidgets('横屏小视口中长菜单可滚到取消，禁用遮罩退出时仍可主动取消', (tester) async {
    await tester.binding.setSurfaceSize(const .new(304, 152));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        const Center(child: CupertinoNavigationBar(middle: '详情')),
        version: .ios18,
      ),
    );
    final context = tester.element(find.byType(CupertinoNavigationBar));
    final result = CupertinoActionSheet.show<int>(
      context,
      dismissible: false,
      actions: [for (var i = 0; i < 5; i++) .new(value: i, child: '操作$i')],
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const .new(2, 2));
    await tester.pumpAndSettle();
    expect(label('操作0'), findsOneWidget);
    await tester.dragFrom(const .new(140, 130), const .new(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(label('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoActionSheet<int>), findsNothing);
    expect(await result, isNull);
  });
}
