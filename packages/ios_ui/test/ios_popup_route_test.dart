import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
  Widget host({CupertinoVersion version = .ios26}) {
    Components.instance = CupertinoComponents(version: version);
    return App(
      child: CupertinoApp(
        home: const Center(child: Div(child: 'Home')),
      ),
    );
  }

  for (final version in CupertinoVersion.values) {
    testWidgets('$version 自定义弹窗不接受隐式退出，禁用与滑选共用门禁，带业务结果返回', (tester) async {
      await tester.pumpWidget(host(version: version));
      await tester.pumpAndSettle();
      final route = CupertinoDialogRoute.show<int>(
        tester.element(label('Home')),
        settings: const .new(name: 'publish'),
        builder: (context) => CupertinoAlertDialog(
          title: 'Publish?',
          actions: [
            .new(child: 'Keep', isDefaultAction: true, onPressed: () => Navigator.pop(context, 2)),
            const .new(child: 'Send', onPressed: null),
            .new(child: 'Discard', isDestructiveAction: true, onPressed: () => Navigator.pop(context, 3)),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(ModalRoute.of(tester.element(label('Keep')))!.settings.name, 'publish');
      expect(tester.getSize(find.byType(CupertinoPopupSurface)).width, version == .ios26 ? 300 : 270);
      await tester.tapAt(const .new(5, 5));
      await tester.tapAt(tester.getCenter(label('Send')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(label('Publish?'), findsOneWidget);
      final finger = await tester.startGesture(tester.getCenter(label('Discard')));
      await finger.moveTo(tester.getCenter(label('Keep')));
      await finger.up();
      await tester.pumpAndSettle();
      expect(label('Publish?'), findsNothing);
      expect(await route, 2);
    });
  }

  testWidgets('底部弹层不缩小背景。软键盘和安全区只扣一次，直接 push 保留正文状态', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final home = tester.element(label('Home'));
    final original = tester.getRect(label('Home'));
    final result = Navigator.of(home).push(
      CupertinoModalPopupRoute<String>(
        insetPadding: const .all(8),
        maxWidth: 320,
        builder: (context) => CupertinoPopupSurface(
          child: SizedBox(
            height: 140,
            width: 450,
            child: Button(onTap: (_) => Navigator.pop(context, 'ok'), child: 'OK'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final surface = find.byType(CupertinoPopupSurface);
    final element = tester.element(surface);
    expect(tester.getRect(label('Home')), original);
    expect(tester.getSize(surface).width, 320);
    expect(tester.getBottomRight(surface).dy, 592);
    tester.view.viewInsets = .new(bottom: 180 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.element(surface), same(element));
    expect(tester.getBottomRight(surface).dy, 412);
    expect(MediaQuery.viewInsetsOf(element).bottom, 0);
    await tester.tap(label('OK'));
    await tester.pumpAndSettle();
    expect(await result, 'ok');
    expect(label('Home'), findsOneWidget);
  });

  testWidgets('从局部主题打开模态面板，保留方向、主题和退出拦截；解除后点击背景返回 null', (tester) async {
    Components.instance = const CupertinoComponents(version: .ios26);
    await tester.pumpWidget(
      App(
        child: const CupertinoApp(
          home: CupertinoTheme(
            data: .new(primaryColor: .new(0xff009900)),
            child: Directionality(
              textDirection: .rtl,
              child: Div(child: 'Source'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final allow = ValueNotifier(false);
    addTearDown(allow.dispose);
    final result = CupertinoModalPopupRoute.show<int>(
      tester.element(label('Source')),
      builder: (context) => ValueListenableBuilder<bool>(
        valueListenable: allow,
        builder: (_, allowed, _) => PopScope<int>(
          canPop: allowed,
          child: const CupertinoPopupSurface(
            child: Div(
              style: .new(padding: .all(18)),
              child: 'Body',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final element = tester.element(label('Body'));
    expect(CupertinoComponents.of(element).version, CupertinoVersion.ios26);
    expect(CupertinoTheme.of(element).primaryColor, const Color(0xff009900));
    expect(Directionality.of(element), TextDirection.rtl);
    await tester.tapAt(const .new(5, 5));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(label('Body'), findsOneWidget);
    allow.value = true;
    await tester.pumpAndSettle();
    await tester.tapAt(const .new(5, 5));
    await tester.pumpAndSettle();
    expect(label('Body'), findsNothing);
    expect(await result, isNull);
  });
}
