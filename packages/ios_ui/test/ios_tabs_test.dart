import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  const items = <BottomTabBarItem>[
    .new(icon: null, label: 'Trips'),
    .new(icon: null, label: 'Saved'),
    .new(icon: null, label: 'Closed', enabled: false),
  ];
  final keys = [for (var i = 0; i < 3; i++) GlobalKey<NavigatorState>()];
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Widget app({CupertinoTabController? controller, ValueChanged<int>? onReselect, CupertinoVersion version = .ios26}) {
    Components.instance = CupertinoComponents(version: version);
    return App(
      child: CupertinoApp(
        home: CupertinoTabScaffold(
          controller: controller,
          items: items,
          onReselect: onReselect,
          tabBuilder: (_, i) => CupertinoTabView(
            navigatorKey: keys[i],
            defaultTitle: 'Tab $i',
            builder: (_) => CupertinoPageScaffold(
              navigationBar: const CupertinoNavigationBar(),
              child: Div(child: 'Root $i'),
            ),
            routes: {'/details': (_) => CupertinoPageScaffold(child: Div(child: 'Page $i'))},
          ),
        ),
      ),
    );
  }

  testWidgets('标签按需创建，各自保留返回历史，只有当前栈接收系统返回', (tester) async {
    final controller = CupertinoTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(app(controller: controller));
    await tester.pumpAndSettle();
    final first = keys[0].currentState!;
    expect(keys[1].currentState, isNull);
    first.pushNamed<void>('/details');
    await tester.pumpAndSettle();
    expect(label('Page 0'), findsOneWidget);
    await tester.tapAt(tester.getCenter(label('Saved').first));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(label('Tab 1'), findsWidgets);
    keys[1].currentState!.pushNamed<void>('/details');
    await tester.pumpAndSettle();
    expect(label('Page 1'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(label('Root 1'), findsWidgets);
    expect(first.canPop(), isTrue);
    controller.index = 0;
    await tester.pumpAndSettle();
    expect(label('Page 0'), findsOneWidget);
    expect(keys[0].currentState, same(first));
    await tester.tapAt(tester.getCenter(label('Closed').first));
    await tester.pumpAndSettle();
    expect(keys[2].currentState, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(label('Root 0'), findsWidgets);
  });

  testWidgets('外部控制器可替换，重选不创建页面，切换版本不丢子导航器', (tester) async {
    final a = CupertinoTabController();
    final b = CupertinoTabController(initialIndex: 1);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    final hits = <int>[];
    await tester.pumpWidget(app(controller: a, onReselect: hits.add));
    final first = keys[0].currentState!;
    await tester.tapAt(tester.getCenter(label('Trips').first));
    await tester.pumpAndSettle();
    expect(hits, [0]);
    await tester.pumpWidget(app(controller: b, version: .ios18));
    await tester.pumpAndSettle();
    a.index = 1;
    a.index = 0;
    await tester.pumpAndSettle();
    expect(label('Root 1'), findsWidgets);
    expect(keys[0].currentState, same(first));
    expect(() => b.index = -1, throwsRangeError);
    b.index = 2;
    await tester.pumpAndSettle();
    expect(b.index, 0);
    expect(keys[2].currentState, isNull);
  });

  testWidgets('根 Sheet 覆盖底栏，局部 Sheet 留在标签自己的 Navigator', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final ctx = tester.element(label('Root 0').first);
    for (final root in [false, true]) {
      final value = CupertinoSheet.show<int>(
        ctx,
        useRootNavigator: root,
        builder: (_) => const Div(child: 'Sheet'),
      );
      await tester.pumpAndSettle();
      final editor = tester.element(label('Sheet'));
      expect(Navigator.of(editor) == keys[0].currentState, !root);
      CupertinoSheet.pop(editor, 3);
      await tester.pumpAndSettle();
      expect(await value, 3);
    }
  });
}
