import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/win/windows/index.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey, TextInputAction;
import 'package:flutter_test/flutter_test.dart';

import 'test_app.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  final panel = find.byKey(const ValueKey('win-start'));
  Finder tile(String name) => find.byKey(ValueKey('start-tile-$name'));
  Future<void> click(WidgetTester tester, Finder finder) async {
    await tester.tap(finder, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  testWidgets('175% 缩放下开始面板贴住任务栏，分组和快捷栏可操作，列表滚动不影响磁贴', (tester) async {
    tester.view.devicePixelRatio = 1.75;
    tester.view.physicalSize = const Size(2560, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(winTestApp());
    final start = find.bySemanticsLabel('开始');
    await click(tester, start);
    expect(tester.getBottomLeft(panel), tester.getTopLeft(start));
    expect(tester.getSize(panel), const Size(1180, 640));
    final dev = tester.getRect(tile('studio'));
    expect(dev.size, const Size.square(100));
    expect(tester.getRect(tile('code')).left - dev.right, 4);
    expect(tester.getRect(tile('store')).left - dev.left, 428);
    final apps = find.byKey(const ValueKey('start-apps'));
    final first = find.descendant(of: apps, matching: find.bySemanticsLabel('el_example')).first;
    final before = tester.getTopLeft(first);
    await tester.drag(apps, const Offset(0, -170));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first).dy, lessThan(before.dy));
    expect(tester.getRect(tile('studio')), dev);
    await click(tester, find.bySemanticsLabel('开始菜单'));
    await click(tester, find.descendant(of: panel, matching: find.bySemanticsLabel('电源')));
    expect(find.bySemanticsLabel('关闭所有窗口'), findsOneWidget);
    await click(tester, find.bySemanticsLabel('关闭所有窗口'));
    expect(panel, findsNothing);
    await click(tester, start);
    await click(tester, tile('code'));
    expect(panel, findsNothing);
    expect(
      tester.widget<WinWindowManager>(find.byType(WinWindowManager)).controller.active?.title,
      'Visual Studio Code',
    );
  }, variant: windows);

  testWidgets('小窗口只保留应用索引，支持 Esc、点外部关闭和从列表打开应用', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(560, 480);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(winTestApp());
    final start = find.bySemanticsLabel('开始');
    await click(tester, start);
    expect(tile('studio'), findsNothing);
    expect(tester.getSize(panel).width, 324);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await click(tester, start);
    await tester.tapAt(const Offset(500, 240), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await click(tester, start);
    await click(tester, find.descendant(of: panel, matching: find.bySemanticsLabel('el_example')).first);
    expect(panel, findsNothing);
    expect(find.bySemanticsLabel('关闭'), findsOneWidget);
  }, variant: windows);

  testWidgets('任务栏搜索打开应用，任务视图可以恢复最小化窗口', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(winTestApp());
    final controller = tester.widget<WinWindowManager>(find.byType(WinWindowManager)).controller;
    await click(tester, find.bySemanticsLabel('搜索'));
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('记事本');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(controller.active?.title, '记事本');
    await click(tester, find.bySemanticsLabel('最小化'));
    expect(controller.active, isNull);
    await click(tester, find.bySemanticsLabel('任务视图'));
    await click(tester, find.bySemanticsLabel('记事本').last);
    expect(controller.active?.title, '记事本');
  }, variant: windows);
}
