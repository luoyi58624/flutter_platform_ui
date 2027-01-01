import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  final home = find.byKey(const ValueKey('home'));
  final detail = find.byKey(const ValueKey('detail'));
  testWidgets('声明式应用入口把路由放在预设里面', (tester) async {
    final delegate = _Delegate();
    addTearDown(delegate.dispose);
    Components.instance = const IosComponents(version: .ios26);
    await tester.pumpWidget(
      App(
        child: IosApp.router(routerConfig: .new(routerDelegate: delegate)),
      ),
    );
    await tester.pumpAndSettle();
    expect(IosComponents.of(tester.element(home)).version, IosVersion.ios26);
  });
  const first = Scaffold(
    appBar: AppBar.buildToolbar(title: 'Home'),
    body: SizedBox.expand(key: ValueKey('home')),
  );
  const second = Scaffold(
    appBar: AppBar.buildToolbar(),
    body: SizedBox.expand(key: ValueKey('detail')),
  );

  testWidgets('版本与颜色切换时保留导航栈，预设进入命名路由和 Sheet', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    Widget app(IosVersion version, Brightness brightness) {
      Components.instance = IosComponents(version: version);
      return App(
        child: IosApp(
          navigatorKey: nav,
          theme: .new(brightness: brightness, primaryColor: const .new(0xffe45e17)),
          routes: {'/details': (_) => second},
          home: first,
        ),
      );
    }

    await tester.pumpWidget(app(.ios18, .light));
    final current = nav.currentState!;
    current.pushNamed<void>('/details');
    await tester.pumpAndSettle();
    final context = tester.element(detail);
    expect(IosComponents.of(context).version, IosVersion.ios18);
    expect(ScrollConfiguration.of(context).getPlatform(context), TargetPlatform.iOS);
    await tester.pumpWidget(app(.ios26, .dark));
    await tester.pumpAndSettle();
    expect(nav.currentState, same(current));
    expect(tester.element(detail), same(context));
    expect(IosComponents.of(context).version, IosVersion.ios26);
    expect(Div.of(context).isDark, isTrue);
    expect(Div.of(context).primary, const Color(0xffe45e17));
    expect(IosColors.label.resolveFrom(context), const Color(0xffffffff));
    IosSheet.show<void>(
      context,
      builder: (_) => const Div(key: ValueKey('edit'), child: 'Edit'),
    );
    await tester.pumpAndSettle();
    final editor = tester.element(find.byKey(const ValueKey('edit')));
    expect(Div.of(editor).isDark, isTrue);
    expect(tester.getTopLeft(detail).dx, closeTo(32, .01));
    IosSheet.pop(editor);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IosNavigationBarBackButton));
    await tester.pumpAndSettle();
    expect(home, findsOneWidget);
  });

  for (final direction in TextDirection.values) {
    testWidgets('$direction 侧滑只从起始边缘触发，取消复位，完成后返回上一页', (tester) async {
      final nav = GlobalKey<NavigatorState>();
      Components.instance = const IosComponents(version: .ios18);
      await tester.pumpWidget(
        App(
          child: IosApp(
            home: first,
            navigatorKey: nav,
            builder: (context, child) => Directionality(textDirection: direction, child: child!),
          ),
        ),
      );
      final state = nav.currentState!;
      final result = state.push(IosPageRoute<int>(builder: (_) => second, title: 'Details'));
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is Div && w.child == 'Details'), findsWidgets);
      final sign = direction == .ltr ? 1.0 : -1.0;
      final x = direction == .ltr ? 8.0 : 792.0;
      await tester.dragFrom(const .new(400, 250), .new(sign * 300, 0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(detail).dx, 0);
      final finger = await tester.startGesture(.new(x, 260));
      await finger.moveBy(.new(sign * 30, 0));
      await finger.moveBy(.new(sign * 170, 0));
      await tester.pump();
      expect(state.userGestureInProgress, isTrue);
      expect(tester.getTopLeft(detail).dx, closeTo(sign * 200, 1));
      expect(tester.getTopLeft(home).dx * sign, inExclusiveRange(-240, 0));
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(detail).dx, 0);
      expect(state.userGestureInProgress, isFalse);
      await tester.dragFrom(.new(x, 225), .new(sign * 510, 0));
      await tester.pumpAndSettle();
      expect(home, findsOneWidget);
      expect(detail, findsNothing);
      expect(state.userGestureInProgress, isFalse);
      expect(await result, isNull);
    });
  }

  testWidgets('返回拦截与全屏表单禁用侧滑，后者由下而上且显示关闭图标', (tester) async {
    Components.instance = const IosComponents(version: .ios18);
    await tester.pumpWidget(App(child: const IosApp(home: first)));
    final nav = Navigator.of(tester.element(home));
    for (final dialog in [true, false]) {
      nav.push(
        IosPageRoute<void>(
          builder: (_) => PopScope<void>(canPop: dialog, child: second),
          fullscreenDialog: dialog,
        ),
      );
      await tester.pump();
      await tester.pump(const .new(milliseconds: 110));
      if (dialog) {
        expect(tester.getTopLeft(detail).dx, 0);
        expect(tester.getTopLeft(detail).dy, greaterThan(44));
      }
      await tester.pumpAndSettle();
      final button = tester.widget<IosNavigationBarBackButton>(find.byType(IosNavigationBarBackButton));
      expect(button.close, dialog);
      await tester.dragFrom(const .new(5, 160), const .new(650, 0));
      await tester.pumpAndSettle();
      expect(detail, findsOneWidget);
      nav.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('声明式页面替换同键正文和行为，不丢失路由', (tester) async {
    Widget app(String label) {
      Components.instance = const IosComponents(version: .ios18);
      return App(
        child: IosApp(
          home: Navigator(
            pages: [
              IosPage<void>(
                key: const ValueKey('ticket'),
                title: label,
                fullscreenDialog: label == 'B',
                maintainState: label != 'B',
                enablePopGesture: label != 'B',
                child: Div(key: ValueKey(label), child: label),
              ),
            ],
            onDidRemovePage: (_) {},
          ),
        ),
      );
    }

    await tester.pumpWidget(app('A'));
    final route = ModalRoute.of(tester.element(find.byKey(const ValueKey('A')))) as IosPageRoute<void>;
    expect(route.title, 'A');
    expect(route.enablePopGesture, isTrue);
    await tester.pumpWidget(app('B'));
    await tester.pumpAndSettle();
    expect(ModalRoute.of(tester.element(find.byKey(const ValueKey('B')))), same(route));
    expect(route.title, 'B');
    expect(route.enablePopGesture, isFalse);
    expect(route.fullscreenDialog, isTrue);
    expect(route.maintainState, isFalse);
    await tester.pumpWidget(app('C'));
    await tester.pumpAndSettle();
    expect(route.title, 'C');
    expect(route.fullscreenDialog, isFalse);
    expect(route.enablePopGesture, isTrue);
  });
}

class _Delegate extends RouterDelegate<Object> with ChangeNotifier {
  @override
  Widget build(BuildContext context) => const SizedBox.expand(key: ValueKey('home'));

  @override
  Future<bool> popRoute() async => false;

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}
