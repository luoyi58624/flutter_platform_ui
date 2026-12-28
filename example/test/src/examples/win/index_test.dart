import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/win/windows/index.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_app.dart';

import '../../../../../packages/core_widgets/test/testing.dart' show RenderDivTestAccess;

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  testWidgets('桌面不创建应用外壳，开始菜单独立于桌面右键菜单', (tester) async {
    await tester.pumpWidget(winTestApp());
    expect(find.byWidgetPredicate((widget) => widget.runtimeType.toString() == 'MaterialApp'), findsNothing);
    expect(find.byType(WidgetsApp), findsNothing);
    expect(find.byType(Overlay), findsOneWidget);
    await tester.tapAt(const Offset(24, 580), kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    await tester.tap(find.bySemanticsLabel('开始'));
    await tester.pumpAndSettle();
    final menu = find.byKey(const ValueKey('win-start'));
    expect(tester.getBottomLeft(menu), const Offset(0, 560));
    expect(tester.getSize(menu).width, 752);
    final terminal = find.byKey(const ValueKey('start-tile-terminal'));
    await ScrollScope.reveal(tester.element(terminal));
    await tester.pumpAndSettle();
    await tester.tap(terminal);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(find.bySemanticsLabel('关闭'), findsOneWidget);
  }, variant: windows);

  testWidgets('任务栏打开和切换两个窗口，显示桌面恢复原先可见窗口，右键只触发桌面', (tester) async {
    await tester.pumpWidget(winTestApp());
    final windows = tester.widget<WinWindowManager>(find.byType(WinWindowManager)).controller;
    Future<void> task(String title) async {
      await tester.tap(find.bySemanticsLabel(title).last, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }

    await task('Google Chrome');
    final browser = windows.active!;
    await task('文件资源管理器');
    final folder = windows.active!;
    expect(windows.windows, hasLength(2));
    expect(folder, isNot(browser));
    await task('Google Chrome');
    expect(windows.active, browser);
    await tester.tapAt(browser.bounds.center, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    await task('Google Chrome');
    expect(browser.minimized, isTrue);
    expect(windows.active, folder);
    await task('显示桌面');
    expect(windows.active, isNull);
    await task('显示桌面');
    expect(windows.active, folder);
    expect(browser.minimized, isTrue);
    await task('Google Chrome');
    expect(windows.active, browser);
    expect(windows.windows, hasLength(2));
    // 不落在应用边框外侧的缩放热区内。
    final desktopPoint = Offset(12, browser.bounds.bottom + 24);
    expect(windows.windows.any((w) => w.bounds.inflate(5).contains(desktopPoint)), isFalse);
    await tester.tapAt(desktopPoint, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsOneWidget);
  }, variant: windows);

  testWidgets('连续反向框选 120 帧只变更命中项，图标不重排，远处图层复用', (tester) async {
    await tester.pumpWidget(winTestApp());
    await tester.pumpAndSettle();
    final selection = tester.widget<BoxSelection>(find.byType(BoxSelection)).controller!;
    final items = find.byType(BoxSelectable);
    final tiles = tester.widgetList<BoxSelectable>(items).toList();
    final renders = tester
        .renderObjectList<RenderDiv>(
          find.byWidgetPredicate(
            (w) => w is Div && w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('desktop-'),
          ),
        )
        .toList();
    expect(tiles.length, 15);
    expect(renders.length, tiles.length);
    final layouts = [for (final r in renders) r.debugLayoutCount];
    final untouched = tester.renderObject(items.last);
    final layer = untouched.debugLayer!.firstChild;
    expect(layer, isNotNull);
    var rebuilds = 0;
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      previous?.call(element, builtOnce);
      if (element.widget is BoxSelectable) rebuilds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = previous);
    final gesture = await tester.startGesture(const Offset(350, 300), kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    for (int i = 1; i <= 120; i++) {
      await gesture.moveTo(Offset(350 - 340 * i / 120, 300 - 290 * i / 120));
      await tester.pump(const Duration(milliseconds: 6));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selection.selectedCount, 9);
    expect(rebuilds, 0);
    expect([for (final r in renders) r.debugLayoutCount], layouts);
    expect(tester.widgetList<BoxSelectable>(items), tiles);
    expect(untouched.debugLayer!.firstChild, same(layer));
    await tester.tapAt(const Offset(330, 360), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(selection.selectedValues, isEmpty);
  }, variant: windows);

  testWidgets('单击选中，双击打开，窗口可最大化、最小化、恢复和关闭', (tester) async {
    await tester.pumpWidget(winTestApp());
    final tile = find.byKey(const ValueKey('desktop-computer'));
    Future<void> click(Finder finder) async {
      await tester.tap(finder, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }

    await click(tile);
    await tester.pump(const Duration(milliseconds: 400));
    final selection = tester.widget<BoxSelection>(find.byType(BoxSelection)).controller!;
    final value = tester.widget<BoxSelectable>(find.ancestor(of: tile, matching: find.byType(BoxSelectable))).value;
    expect(selection.selectedValues, {value});
    await tester.tapAt(const Offset(400, 100), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(selection.selectedValues, isEmpty);
    await click(tile);
    await tester.pump(const Duration(milliseconds: 70));
    await click(tile);
    final close = find.bySemanticsLabel('关闭');
    expect(close, findsOneWidget);
    await click(find.bySemanticsLabel('最大化'));
    expect(tester.getTopRight(close), const Offset(800, 0));
    await click(find.bySemanticsLabel('最小化'));
    expect(close, findsNothing);
    await click(find.bySemanticsLabel('此电脑').last);
    expect(close, findsOneWidget);
    await click(close);
    expect(close, findsNothing);
  }, variant: windows);
}
