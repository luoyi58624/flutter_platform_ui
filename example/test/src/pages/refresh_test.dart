import 'package:example/main.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(label('下拉刷新'));
    await tester.tap(label('下拉刷新'));
    await tester.pumpAndSettle();
  }

  final list = find.byType(Scroll);
  final scrollable = find.descendant(of: list, matching: find.byType(Scrollable));

  testWidgets('点击示例轨道并拖回顶部，正文位置同步但不会触发刷新', (tester) async {
    await open(tester);
    final position = tester.state<ScrollableState>(scrollable).position;
    final bounds = tester.getRect(list);
    final track = bounds.centerRight - const Offset(6, 0);
    final mouse = await tester.startGesture(track, kind: .mouse);
    await tester.pump();
    expect(position.pixels, closeTo(position.maxScrollExtent / 2, .1));
    await mouse.moveTo(bounds.topRight - const Offset(6, 100));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(label('已刷新 0 次'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  for (final (kind, platform) in [
    (PointerDeviceKind.touch, TargetPlatform.android),
    (PointerDeviceKind.mouse, TargetPlatform.windows),
  ]) {
    testWidgets('首页打开下拉刷新，回拉取消，松手刷新后新增记录：${kind.name}', (tester) async {
      await open(tester);
      expect(tester.widget<Scroll>(list).refresher, same(const Refresher()));
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(position.viewportDimension));
      position.jumpTo(300);
      await tester.pump();
      final drag = await tester.startGesture(tester.getCenter(list), kind: kind);
      addTearDown(drag.removePointer);
      await drag.moveBy(const Offset(0, 120));
      await drag.up();
      await tester.pumpAndSettle();
      expect(position.pixels, inExclusiveRange(0, 300));
      expect(label('已刷新 0 次'), findsOneWidget);

      position.jumpTo(0);
      await tester.pump();
      await drag.down(tester.getCenter(list));
      await drag.moveBy(const Offset(0, 120));
      await tester.pumpAndSettle();
      await drag.moveBy(const Offset(0, -80));
      await drag.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(label('已刷新 0 次'), findsOneWidget);

      await drag.down(tester.getCenter(list));
      await drag.moveBy(const Offset(0, 120));
      await tester.pumpAndSettle();
      await drag.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(label('已刷新 0 次'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(label('已刷新 1 次'), findsOneWidget);
      expect(tester.getTopLeft(label('第 1 次刷新')).dy, lessThan(tester.getTopLeft(label('首次加载')).dy));
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('桌面端在原位置切换滚动物理，只有开启回弹才允许拖出底部', (tester) async {
    await open(tester);
    final state = tester.state<ScrollableState>(scrollable);
    state.position.jumpTo(state.position.maxScrollExtent);
    await tester.pumpAndSettle();
    for (final bounce in [false, true, false]) {
      final position = state.position;
      expect(position.pixels, closeTo(position.maxScrollExtent, .01));
      final drag = await tester.startGesture(tester.getCenter(list), kind: .mouse);
      await drag.moveBy(const Offset(0, -80));
      await tester.pump();
      expect(position.outOfRange, bounce);
      await drag.up();
      await drag.removePointer();
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(position.maxScrollExtent, .01));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
