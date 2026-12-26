import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';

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
  final bar = find.descendant(
    of: list,
    matching: find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter),
  );
  ScrollbarPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(bar).foregroundPainter! as ScrollbarPainter;

  testWidgets('桌面默认滚动条悬停显示，按下轨道直接定位，同一次按压拖回顶部不会触发刷新', (tester) async {
    await open(tester);
    final position = tester.state<ScrollableState>(scrollable).position;
    final bounds = tester.getRect(bar);
    final thumb = painter(tester);
    final track = bounds.centerRight - Offset(thumb.thickness / 2 + thumb.crossAxisMargin, 0);
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: bounds.center);
    await mouse.moveTo(track);
    await tester.pumpAndSettle();
    expect(thumb.fadeoutOpacityAnimation.value, 1);
    await mouse.down(track);
    expect(position.pixels, closeTo(position.maxScrollExtent / 2, .1));
    await mouse.moveBy(const Offset(0, 50));
    await tester.pump();
    expect(position.pixels, greaterThan(position.maxScrollExtent / 2));
    await mouse.moveTo(bounds.topRight - const Offset(3, 100));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(label('已刷新 0 次'), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('下拉刷新默认接入平台滚动条和刷新器，回拉取消，松手后新增记录', (tester) async {
    await open(tester);
    final scroll = tester.widget<Scroll>(list);
    expect(scroll.scrollbar, isNull, reason: '示例不应覆盖平台滚动条');
    expect(scroll.refresher, isNull, reason: '示例不应覆盖平台刷新器');
    expect(bar, findsOneWidget);
    final thumb = painter(tester);
    expect(thumb.fadeoutOpacityAnimation.value, 0);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(position.viewportDimension));
    position.jumpTo(300);
    await tester.pumpAndSettle();
    expect(thumb.fadeoutOpacityAnimation.value, 1);
    final drag = await tester.startGesture(
      tester.getCenter(list),
      kind: defaultTargetPlatform.isDesktop ? .mouse : .touch,
    );
    addTearDown(drag.removePointer);
    await drag.moveBy(const Offset(0, 120));
    await drag.up();
    await tester.pumpAndSettle();
    expect(position.pixels, inExclusiveRange(0, 300));
    expect(label('已刷新 0 次'), findsOneWidget);

    position.jumpTo(0);
    await tester.pump();
    await drag.down(tester.getCenter(list));
    // 覆盖 Android 的 128 像素触发行程及让位式刷新器的下拉阻尼。
    // 让位式指示器达标后会持续旋转，松手之前不能等待动画全部结束。
    await drag.moveBy(const Offset(0, 180));
    await tester.pump();
    await drag.moveBy(const Offset(0, -140));
    await drag.up();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(label('已刷新 0 次'), findsOneWidget);

    await drag.down(tester.getCenter(list));
    await drag.moveBy(const Offset(0, 180));
    await tester.pump();
    await drag.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(label('已刷新 0 次'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(label('已刷新 1 次'), findsOneWidget);
    expect(tester.getTopLeft(label('第 1 次刷新')).dy, lessThan(tester.getTopLeft(label('首次加载')).dy));
  }, variant: TargetPlatformVariant.all());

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
