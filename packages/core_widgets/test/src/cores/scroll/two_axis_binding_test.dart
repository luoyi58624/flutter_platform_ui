import 'package:core_widgets/cores.dart'
    show ScrollState, ScrollDriver, ScrollScope, Div, EventEngin, NoScrollbar, Scroll, TwoAxisScroll;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/src/cores/scroll/viewport.dart' show VirtualViewport, ScrollViewport;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final view = find.byType(TwoAxisScroll);

  for (final keepX in [true, false]) {
    testWidgets('同一个 PageStorageKey 记住两轴，横轴 keepOffset=$keepX', (tester) async {
      final bucket = PageStorageBucket();
      final x = ScrollDriver(initialPixels: 7, keepOffset: keepX), y = ScrollDriver();
      addTearDown(x.dispose);
      addTearDown(y.dispose);
      Future<void> show() => tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: PageStorage(
            bucket: bucket,
            child: TwoAxisScroll.virtual(
              key: const PageStorageKey('board'),
              horizontalController: x,
              verticalController: y,
              scrollbars: false,
              contentWidth: (_) => 1600,
              segments: const [SizedBox(height: 2000)],
            ),
          ),
        ),
      );
      await show();
      y.jumpTo(302);
      x.jumpTo(188);
      await tester.pumpWidget(const SizedBox.shrink());
      await show();
      expect(y.offset, 302);
      expect(x.offset, keepX ? 188 : 7);
    });
  }

  Future<(ScrollDriver, ScrollDriver)> mount(
    WidgetTester tester, {
    Event? body,
    Event? ancestor,
    GlobalKey<ScrollState>? outer,
    double width = 1200,
    Set<PointerDeviceKind> devices = const {.touch},
  }) async {
    final x = ScrollDriver(), y = ScrollDriver();
    addTearDown(x.dispose);
    addTearDown(y.dispose);
    Widget scroll = TwoAxisScroll.virtual(
      horizontalController: x,
      verticalController: y,
      physics: .clamp,
      scrollbars: false,
      contentWidth: (_) => width,
      segments: [
        SizedBox(
          child: SizedBox(height: 1000, child: Div(event: body)),
        ),
      ],
    );
    if (outer != null) {
      scroll = Scroll(
        key: outer,
        scrollbar: const NoScrollbar(),
        physics: .clamp,
        child: [
          SizedBox(height: 200, child: scroll),
          const SizedBox(height: 900),
        ],
      );
    }
    if (ancestor != null) scroll = Div(event: ancestor, child: scroll);
    await tester.pumpWidget(
      EventEngin.root(
        child: Directionality(
          textDirection: .ltr,
          child: ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(dragDevices: devices, overscroll: false),
            child: Center(child: SizedBox(width: 240, height: 200, child: scroll)),
          ),
        ),
      ),
    );
    await tester.pump();
    return (x, y);
  }

  testWidgets('允许鼠标拖动正文时，只在滚动胜出后锁光标，按下和取消不锁', (tester) async {
    final (_, y) = await mount(
      tester,
      devices: {.mouse},
      body: const .new(cursor: SystemMouseCursors.click),
    );
    final point = tester.getCenter(view);
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    final tracker = tester.binding.mouseTracker;
    await mouse.addPointer(location: point);
    await mouse.down(point);
    await tester.pump();
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
    await mouse.moveBy(const .new(0, -40));
    await tester.pump();
    expect(y.offset, greaterThan(0));
    expect(tracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    await mouse.cancel();
    await tester.pumpAndSettle();
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
  });

  testWidgets('独立根拖选时滚轮只投递一次，滚动后的正文不激活悬停', (tester) async {
    var signals = 0, enters = 0;
    final (_, y) = await mount(
      tester,
      body: .new(
        onDragStart: (e) => e.eagerGesture(),
        onPointerSignal: (_) => signals++,
        onPointerEnter: (_) => enters++,
      ),
    );
    final point = tester.getCenter(view);
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: point);
    await mouse.down(point);
    await mouse.moveBy(const .new(40, 0));
    await tester.pump();
    await tester.sendEventToBinding(PointerScrollEvent(position: point, scrollDelta: const .new(0, 80)));
    await tester.pumpAndSettle();
    expect(signals, 1);
    expect(y.offset, greaterThan(0));
    expect(enters, 1);
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    await mouse.up();
    await tester.pump();
    expect(enters, 2);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('平滑横滚只合并帧尾悬停，真实移鼠和按下仍然命中正文', (tester) async {
    var enters = 0, exits = 0, downs = 0;
    final (x, y) = await mount(
      tester,
      body: .new(
        cursor: SystemMouseCursors.text,
        onPointerEnter: (_) => enters++,
        onPointerExit: (_) => exits++,
        onPointerDown: (_) => downs++,
      ),
    );
    final point = tester.getCenter(view);
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    final tracker = tester.binding.mouseTracker;
    await mouse.addPointer(location: point);
    await tester.pump();
    expect(enters, 1);
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.text);
    Future<void> wheel(Offset position) => tester.sendEventToBinding(
      PointerScrollEvent(kind: .mouse, position: position, scrollDelta: const .new(120, 0)),
    );
    await wheel(point);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 64));
    expect((enters, exits), (1, 1));
    expect(tracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    expect(x.offset, inExclusiveRange(0, 120));
    expect(y.offset, 0);

    final moved = point + const .new(8, 0);
    await mouse.moveTo(moved);
    await tester.pump(const .new(milliseconds: 16));
    expect((enters, exits), (2, 1));
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.text);
    await wheel(moved);
    await tester.pump(const .new(milliseconds: 16));
    expect((enters, exits), (2, 2));
    await mouse.down(moved);
    expect(downs, 1);
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const .new(milliseconds: 500));
    expect(enters, 2, reason: '卸载后不得补发过期的进入');
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('独立根双轴正文与点击竞争，首笔 20 起拖、次笔 60 跟手，转向不串轴，取消后可重新选轴', (tester) async {
    var taps = 0;
    final (x, y) = await mount(tester, body: .new(onTap: (_) => taps++));
    final center = tester.getCenter(view);
    await tester.tapAt(center);
    expect(taps, 1);

    // 与 Tree 的横向短拖相同：只有两次移动，不能等到第二笔才过阈值。
    final first = await tester.startGesture(center);
    await first.moveBy(const .new(-20, 0));
    await first.moveBy(const .new(-60, 0));
    expect(x.offset, closeTo(60, .01));
    await first.moveBy(const .new(0, -80));
    expect(x.offset, closeTo(60, .01));
    expect(y.offset, 0);
    await first.cancel();
    await tester.pumpAndSettle();
    expect(x.position.isScrollingNotifier.value, isFalse);
    expect(y.position.isScrollingNotifier.value, isFalse);

    final second = await tester.startGesture(center);
    await second.moveBy(const .new(0, -20));
    await second.moveBy(const .new(0, -60));
    await second.moveBy(const .new(-80, 0));
    await second.up();
    await tester.pumpAndSettle();
    expect(x.offset, closeTo(60, .01));
    expect(y.offset, closeTo(60, .01));
    expect(taps, 1, reason: '拖动、取消均不应补发正文点击');
    await tester.tapAt(center);
    expect(taps, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('双轴父子接力只在起手时选层，途中撞边不转交，下一次贴边起拖才交给外层', (tester) async {
    final outer = GlobalKey<ScrollState>();
    final (x, y) = await mount(tester, outer: outer);
    final end = y.position.maxScrollExtent;
    y.jumpTo(end - 10);
    await tester.pump();

    final first = await tester.startGesture(tester.getCenter(view));
    await first.moveBy(const .new(0, -20));
    await first.moveBy(const .new(0, -60));
    await first.moveBy(const .new(0, -40));
    await first.up();
    await tester.pumpAndSettle();
    expect(y.offset, end);
    expect(outer.currentState!.offset, 0);

    final next = await tester.startGesture(tester.getCenter(view));
    await next.moveBy(const .new(0, -20));
    await next.moveBy(const .new(0, -60));
    expect(outer.currentState!.offset, closeTo(60, .01));
    await next.moveBy(const .new(0, 20));
    await next.up();
    await tester.pumpAndSettle();
    expect(outer.currentState!.offset, closeTo(40, .01));
    expect(y.offset, end);
    expect(x.offset, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('双轴拖动换指不跳变，第二指取消后原指沿同一轴接回且不继承速度', (tester) async {
    var downs = 0;
    final (x, y) = await mount(tester, body: .new(onPointerDown: (_) => downs++));
    final point = tester.getCenter(view);
    final first = await tester.startGesture(point);
    expect(downs, 1);
    await first.moveBy(const .new(-35, 0));
    expect(x.offset, closeTo(35, .01));
    final second = await tester.startGesture(point + const Offset(80, -30));
    expect(downs, 1, reason: '横轴拖动中第二指只接管视口，不应按到正文');
    await second.moveBy(const .new(-20, -70), timeStamp: const .new(milliseconds: 10));
    await second.moveBy(const .new(-20, 0), timeStamp: const .new(milliseconds: 20));
    expect(x.offset, closeTo(75, .01));
    await first.moveBy(const .new(-30, 0));
    expect(x.offset, closeTo(75, .01));
    await second.cancel(timeStamp: const .new(milliseconds: 21));
    expect(x.position.isScrollingNotifier.value, isTrue);
    await first.moveBy(const .new(-10, 0));
    await first.up();
    await tester.pumpAndSettle();
    expect(x.offset, closeTo(85, .01));
    expect(y.offset, 0);
    expect(x.position.isScrollingNotifier.value, isFalse);
    await tester.tapAt(point);
    expect(downs, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根横向没有行程时让出横拖，下一次纵拖仍归正文', (tester) async {
    var outside = 0.0;
    final (x, y) = await mount(
      tester,
      width: 240,
      ancestor: .new(onHorizontalDragUpdate: (e) => outside += e.delta.dx),
    );
    expect(x.position.maxScrollExtent, 0);
    await tester.drag(view, const .new(-80, 0));
    expect(outside, closeTo(-60, .01));
    expect((x.offset, y.offset), (0, 0));
    await tester.drag(view, const .new(0, -80));
    expect(y.offset, greaterThan(40));
    expect(outside, closeTo(-60, .01));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根子项独占横拖后，双轴不再跟手或留下按压活动', (tester) async {
    var moved = 0.0;
    final (x, y) = await mount(
      tester,
      body: .new(
        onHorizontalDragStart: (e) => expect(e.eagerGesture(), isTrue),
        onHorizontalDragUpdate: (e) => moved += e.delta.dx,
      ),
    );
    await tester.drag(view, const .new(-80, 0));
    await tester.pumpAndSettle();
    expect(moved, closeTo(-60, .01));
    expect((x.offset, y.offset), (0, 0));
    expect(x.position.isScrollingNotifier.value, isFalse);
    expect(y.position.isScrollingNotifier.value, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根按原设备策略区分触摸和笔，视口与子树继续暴露可拖动设备', (tester) async {
    const devices = {PointerDeviceKind.stylus};
    final (x, y) = await mount(tester, devices: devices);
    final viewport = tester.renderObject<ScrollViewport>(find.byType(VirtualViewport));
    expect(viewport.effectiveContentDragDevices, devices);
    expect(ScrollConfiguration.of(tester.element(find.byType(VirtualViewport))).dragDevices, devices);
    await tester.drag(view, const .new(0, -80));
    expect((x.offset, y.offset), (0, 0));
    await tester.drag(view, const .new(0, -80), kind: .stylus);
    expect(x.offset, 0);
    expect(y.offset, greaterThan(40));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final reverse in [false, true]) {
    testWidgets('定位内层目标：纵向、横向和外部视口各用自己的坐标 reverse=$reverse', (tester) async {
      final x = ScrollDriver(), y = ScrollDriver(), outer = GlobalKey<ScrollState>();
      addTearDown(x.dispose);
      addTearDown(y.dispose);
      const target = ValueKey('远处');
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: 240,
              height: 200,
              child: Scroll(
                key: outer,
                child: [
                  const SizedBox(height: 300),
                  SizedBox(
                    height: 200,
                    child: TwoAxisScroll.virtual(
                      horizontalController: x,
                      verticalController: y,
                      reverseHorizontal: reverse,
                      scrollbars: false,
                      contentWidth: (_) => 1200,
                      segments: const [
                        Padding(
                          padding: .only(top: 500, left: 600, right: 560, bottom: 400),
                          child: SizedBox(key: target, height: 40),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 500),
                ],
              ),
            ),
          ),
        ),
      );
      await ScrollScope.reveal(tester.element(find.byKey(target)), alignment: .5);
      await tester.pump();
      expect(x.offset, reverse ? 460 : 500);
      expect(y.offset, 420);
      expect(outer.currentState!.offset, 300);
      expect(tester.getCenter(find.byKey(target)), tester.getCenter(view));
    });
  }
}
