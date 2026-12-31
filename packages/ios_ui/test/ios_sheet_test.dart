import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  const page = ValueKey('page');
  const panel = ValueKey('panel');
  const body = SizedBox.expand(key: panel);
  final back = find.byKey(page);
  final front = find.byKey(panel);

  Widget host({CupertinoVersion version = .ios26, bool reduce = false}) {
    Components.instance = CupertinoComponents(version: version);
    return App(
      child: WidgetsApp(
        color: const .new(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (context, navigator) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: navigator!,
        ),
        home: const SizedBox.expand(
          key: page,
          child: Div(child: 'Home'),
        ),
      ),
    );
  }

  test('停靠配置非法时立即报错', () {
    expect(() => CupertinoSheetRoute<void>(builder: (_) => body, detents: const {}), throwsArgumentError);
    expect(() => CupertinoSheetRoute<void>(builder: (_) => body, initialDetent: .medium), throwsArgumentError);
    expect(() => CupertinoSheetRoute<void>(builder: (_) => body, topGap: double.nan), throwsArgumentError);
  });

  for (final version in CupertinoVersion.values) {
    testWidgets('$version 真实后页按进度缩放，结果回传且保留同一棵子树', (tester) async {
      await tester.pumpWidget(host(version: version));
      final original = tester.element(back);
      final result = CupertinoSheet.show<String>(original, builder: (_) => body);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 90));
      final x = tester.getTopLeft(back).dx;
      expect(x, greaterThan(0));
      expect(x, lessThan(32));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(back).dx, closeTo(32, .1));
      expect(tester.getTopLeft(front).dy, closeTo(72, .1));
      expect(tester.element(back), same(original));
      CupertinoSheet.pop(tester.element(front), 'saved');
      await tester.pumpAndSettle();
      expect(await result, 'saved');
      expect(front, findsNothing);
      expect(tester.getTopLeft(back), Offset.zero);
      expect(tester.element(back), same(original));
    });
  }

  testWidgets('抓手、程序吸附、半途取消和下拖退出共用进度', (tester) async {
    await tester.pumpWidget(host());
    final changes = <CupertinoSheetDetent>[];
    final result = CupertinoSheet.show<int>(
      tester.element(back),
      detents: const {.large, .medium},
      builder: (_) => body,
      onDetentChanged: changes.add,
    );
    await tester.pumpAndSettle();
    final route = CupertinoSheet.of(tester.element(front));
    expect(route.currentDetent, CupertinoSheetDetent.medium);
    expect(tester.getTopLeft(back).dx, closeTo(16, .1));
    final medium = tester.getTopLeft(front).dy;
    await tester.tapAt(.new(400, medium - 16));
    await tester.pumpAndSettle();
    expect(changes, [CupertinoSheetDetent.large]);
    await tester.dragFrom(const .new(400, 64), const .new(0, 400), kind: .mouse);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(front).dy, closeTo(80, .1));
    expect(changes, [CupertinoSheetDetent.large]);
    final gesture = await tester.startGesture(const .new(400, 64));
    await gesture.moveBy(const .new(0, 24));
    await gesture.moveBy(const .new(0, 100));
    await tester.pump();
    expect(tester.getTopLeft(front).dy, inExclusiveRange(80, medium));
    expect(tester.getTopLeft(back).dx, inExclusiveRange(16, 32));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(front).dy, closeTo(80, .1));
    route.snapTo(.medium);
    await tester.pumpAndSettle();
    expect(changes, [CupertinoSheetDetent.large, CupertinoSheetDetent.medium]);
    await tester.dragFrom(.new(400, medium - 16), const .new(0, 225));
    await tester.pumpAndSettle();
    expect(front, findsNothing);
    expect(await result, isNull);
    expect(tester.getTopLeft(back), Offset.zero);
  });

  testWidgets('不可随意关闭时忽略背景、系统返回和下拖；手动 pop 仍可用', (tester) async {
    await tester.pumpWidget(host(reduce: true));
    CupertinoSheet.show<void>(tester.element(back), builder: (_) => body, dismissible: false);
    await tester.pumpAndSettle();
    final route = CupertinoSheet.of(tester.element(front));
    expect(route.transitionDuration, Duration.zero);
    expect(() => route.snapTo(.medium), throwsArgumentError);
    await tester.tapAt(const .new(400, 15));
    await tester.binding.handlePopRoute();
    await tester.dragFrom(const .new(400, 60), const .new(0, 340));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(front).dy, closeTo(72, .1));
    CupertinoSheet.pop(tester.element(front));
    await tester.pumpAndSettle();
    expect(front, findsNothing);
  });

  testWidgets('正文拒绝退出后回弹至原高度；极低视口下不溢出', (tester) async {
    await tester.pumpWidget(host());
    CupertinoSheet.show<void>(tester.element(back), builder: (_) => const PopScope<void>(canPop: false, child: body));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(front);
    await tester.dragFrom(const .new(400, 58), const .new(0, 410));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(front), top);
    tester.view.viewInsets = .new(bottom: 580 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(front).dy, closeTo(20, .1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('正文列表先展开面板再滚动，回到顶部才允许拖走', (tester) async {
    await tester.pumpWidget(host());
    CupertinoSheet.show<void>(
      tester.element(back),
      detents: const {.medium, .large},
      builder: (_) => Scroll(
        key: panel,
        primary: false,
        children: [for (var i = 0; i < 28; i++) SizedBox(height: 48, child: Div(child: 'Row $i'))],
      ),
    );
    await tester.pumpAndSettle();
    final route = CupertinoSheet.of(tester.element(front));
    final finger = await tester.startGesture(const .new(400, 520));
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const .new(0, -50));
      await tester.pump(const .new(milliseconds: 50));
    }
    await tester.pump(const .new(milliseconds: 200));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(front).dy, closeTo(80, .1));
    expect(route.currentDetent, CupertinoSheetDetent.large);
    final backDown = await tester.startGesture(const .new(400, 140));
    await backDown.moveBy(const .new(0, 48));
    await tester.pump();
    expect(tester.getTopLeft(front).dy, closeTo(80, .1));
    await backDown.moveBy(const .new(0, 235));
    await tester.pump();
    expect(tester.getTopLeft(front).dy, greaterThan(150));
    await backDown.cancel();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(front).dy, closeTo(80, .1));
  });

  testWidgets('适配底部键盘；上层关闭不移除下层的 Sheet', (tester) async {
    await tester.pumpWidget(host());
    CupertinoSheet.show<void>(tester.element(back), builder: (_) => body, showDragHandle: false, enableDrag: false);
    await tester.pumpAndSettle();
    tester.view.viewInsets = .new(bottom: 200 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(front).dy, 400);
    expect(MediaQuery.of(tester.element(front)).viewInsets.bottom, 0);
    CupertinoSheet.show<void>(tester.element(front), builder: (_) => const Div(child: 'Second'));
    await tester.pumpAndSettle();
    await tester.tapAt(const .new(400, 18));
    await tester.pumpAndSettle();
    expect(front, findsOneWidget);
    await tester.tapAt(const .new(400, 125));
    await tester.pumpAndSettle();
    expect(front, findsOneWidget);
    await tester.tapAt(const .new(400, 10));
    await tester.pumpAndSettle();
    expect(front, findsNothing);
  });
}
