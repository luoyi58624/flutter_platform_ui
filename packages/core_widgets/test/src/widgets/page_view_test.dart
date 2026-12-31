import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout.dart';

// 原始动作与断言来自旧仓库 nested_test.dart:3418 和 official_nested_scroll_test.dart。
// 只把外层宿主换成 PageView，保留途中锁定、新起手让位、反拖及惯性契约。

Future<(PageDriver, ScrollState, GlobalKey<ScrollState>)> _pump(
  WidgetTester tester,
  Axis axis, {
  bool disabled = false,
}) async {
  final pages = PageDriver(initialPage: 1);
  final inner = GlobalKey<ScrollState>();
  addTearDown(pages.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: ScrollConfiguration(
        behavior: ScrollBehavior().copyWith(
          scrollbars: false,
          overscroll: false,
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        child: TestFrame(
          child: TestBox(
            width: 300,
            height: 300,
            child: PageView(
              controller: pages,
              scrollDirection: axis,
              physics: disabled ? .locked : .clamp,
              children: [
                Div(style: Style(bgColor: Color(0xFF2196F3))),
                KeyedSubtree(
                  key: ValueKey('inner'),
                  child: Scroll(
                    key: inner,
                    scrollAxis: axis,
                    physics: .clamp,
                    children: [TestBox(width: 900, height: 900)],
                  ),
                ),
                Div(style: Style(bgColor: Color(0xFF4CAF50))),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return (pages, tester.state<ScrollState>(find.byType(Scroll).first), inner);
}

Future<(PageDriver, ScrollState, ScrollState)> _pumpPages(
  WidgetTester tester,
  Axis axis, {
  bool disabled = false,
  bool reverse = false,
  PageDriver? shared,
}) async {
  final pages = PageDriver(initialPage: 1);
  final inner = shared ?? .new();
  addTearDown(pages.dispose);
  addTearDown(inner.dispose);
  Widget child = TestBox(
    width: 300,
    height: 300,
    child: PageView(
      controller: pages,
      scrollDirection: axis,
      reverse: reverse,
      allowImplicitScrolling: true,
      physics: disabled ? .locked : .clamp,
      children: [
        Div(style: Style(bgColor: Color(0xFF2196F3))),
        PageView(
          key: ValueKey('inner'),
          controller: inner,
          scrollDirection: axis,
          reverse: reverse,
          physics: .clamp,
          children: [
            for (final color in [Color(0xFFF44336), Color(0xFFFF9800), Color(0xFFFFEB3B)])
              Div(style: Style(bgColor: color)),
          ],
        ),
        Div(style: Style(bgColor: Color(0xFF4CAF50))),
      ],
    ),
  );
  if (shared != null) {
    child = Row(
      mainAxisSize: .min,
      children: [
        child,
        TestBox(
          width: 300,
          height: 300,
          child: PageView(
            key: ValueKey('shared-sibling'),
            controller: shared,
            children: [
              Div(style: Style(bgColor: Color(0xFF9C27B0))),
              Div(style: Style(bgColor: Color(0xFFE91E63))),
            ],
          ),
        ),
      ],
    );
  }
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: ScrollConfiguration(
        behavior: ScrollBehavior().copyWith(
          scrollbars: false,
          overscroll: false,
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        child: TestFrame(child: child),
      ),
    ),
  );
  final innerScroll = find.descendant(of: find.byKey(ValueKey('inner')), matching: find.byType(Scroll));
  return (pages, tester.state<ScrollState>(find.byType(Scroll).first), tester.state<ScrollState>(innerScroll));
}

// 贴在分页起点外侧的协作方：接住起点方向的贴边余量，反向时先收回。
class _Panel extends NestedScrollParent {
  double pulled = 0;
  final log = <String>[];

  @override
  void onNestedScrollStart(Axis axis, ScrollDeltaSource source) => log.add('start');

  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    if (delta >= 0 || pulled == 0) return 0;
    final taken = -delta < pulled ? -delta : pulled;
    pulled -= taken;
    return -taken;
  }

  @override
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) {
    if (unconsumed <= 0) return 0;
    pulled += unconsumed;
    return unconsumed;
  }

  @override
  double onNestedPreFling(double velocity) {
    log.add('fling');
    return velocity;
  }

  @override
  void onNestedScrollCancel() => log.add('cancel');

  @override
  void onNestedScrollEnd() => log.add('end');
}

// 沿用旧测试的输入适配：触屏、鼠标与原生触控板使用同一段动作。
class _Input {
  _Input(this.tester, this.point, this.kind, this.stamp);
  final WidgetTester tester;
  final Offset point;
  final PointerDeviceKind kind;
  Duration stamp;
  Offset pan = Offset.zero;
  TestGesture? gesture;

  static Future<_Input> start(WidgetTester tester, PointerDeviceKind kind) async {
    final input = _Input(
      tester,
      tester.getCenter(find.byKey(ValueKey('inner'))),
      kind,
      tester.binding.currentSystemFrameTimeStamp,
    );
    if (kind == .trackpad) {
      await tester.sendEventToBinding(
        PointerPanZoomStartEvent(pointer: 79, position: input.point, timeStamp: input.stamp),
      );
    } else {
      input.gesture = await tester.createGesture(kind: kind);
      addTearDown(input.gesture!.removePointer);
      await input.gesture!.down(input.point, timeStamp: input.stamp);
    }
    await tester.pump();
    return input;
  }

  Future<void> move(Offset delta, {int milliseconds = 16}) async {
    final duration = Duration(milliseconds: milliseconds);
    stamp += duration;
    if (kind == .trackpad) {
      pan += delta;
      await tester.sendEventToBinding(
        PointerPanZoomUpdateEvent(pointer: 79, position: point, pan: pan, panDelta: delta, timeStamp: stamp),
      );
    } else {
      await gesture!.moveBy(delta, timeStamp: stamp);
    }
    await tester.pump(duration);
  }

  Future<void> end({bool cancel = false, bool fling = false}) async {
    final duration = Duration(milliseconds: fling ? 1 : 1000);
    stamp += duration;
    await tester.pump(duration);
    if (kind == .trackpad) {
      await tester.sendEventToBinding(PointerPanZoomEndEvent(pointer: 79, position: point, timeStamp: stamp));
    } else if (cancel) {
      await gesture!.cancel(timeStamp: stamp);
    } else {
      await gesture!.up(timeStamp: stamp);
    }
    await tester.pumpAndSettle();
  }
}

void main() {
  Widget frame(PageDriver pages, double width, {double? second}) => Directionality(
    textDirection: .ltr,
    child: Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          for (final w in [width, ?second])
            SizedBox(
              width: w,
              height: 200,
              child: PageView.builder(controller: pages, itemCount: 5, itemBuilder: (_, _) => const SizedBox.expand()),
            ),
        ],
      ),
    ),
  );

  testWidgets('animateToPage 途中视口从 300 加宽到 600，按原进度到达目标页', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300));
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    final animation = pages.animateToPage(2, duration: const .new(milliseconds: 500), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    expect(scroll.offset, closeTo(240, .01));

    await tester.pumpWidget(frame(pages, 600));
    expect(tester.state<ScrollState>(find.byType(Scroll)), same(scroll));
    expect(scroll.offset, closeTo(480, .01));
    await tester.pump(const .new(milliseconds: 150));
    final midway = pages.page;
    await tester.pump(const .new(milliseconds: 150));
    final atDeadline = scroll.offset;
    await tester.pumpAndSettle();
    await animation;
    expect(scroll.offset, closeTo(1200, .01));
    expect(pages.page, 2);
    expect(midway, closeTo(1.4, .001));
    expect(atDeadline, closeTo(1200, .01));
  });

  testWidgets('共享 PageDriver 的两个视口同时缩窄和加宽，各自换算动画起点与终点', (tester) async {
    final pages = PageDriver(initialPage: 1, viewportFraction: .8);
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 600, second: 300));
    final first = tester.state<ScrollState>(find.byType(Scroll).first);
    final second = tester.state<ScrollState>(find.byType(Scroll).last);
    final animation = pages.animateToPage(3, duration: const .new(milliseconds: 400), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    await tester.pumpWidget(frame(pages, 300, second: 500));
    await tester.pump(const .new(milliseconds: 100));
    expect(first.offset, closeTo(480, .01));
    expect(second.offset, closeTo(800, .01));
    await tester.pumpAndSettle();
    await animation;
    expect(first.offset, closeTo(720, .01));
    expect(second.offset, closeTo(1200, .01));
  });

  testWidgets('动画途中收缩为零再按新分页比例恢复，沿用原时钟与请求', (tester) async {
    final original = PageDriver();
    final next = PageDriver(viewportFraction: .5);
    addTearDown(original.dispose);
    addTearDown(next.dispose);
    await tester.pumpWidget(frame(original, 300));
    var completions = 0;
    final animation = original
        .animateToPage(4, duration: const .new(milliseconds: 400), curve: Curves.linear)
        .then((_) => completions++);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    await tester.pumpWidget(frame(original, 0));
    expect(original.page, isNull);
    await tester.pump(const .new(milliseconds: 100));
    expect(completions, 0);
    await tester.pumpWidget(frame(next, 300));
    expect(next.page, closeTo(2, .001));
    await tester.pump(const .new(milliseconds: 200));
    expect(next.page, 4);
    await tester.pumpAndSettle();
    await animation;
    expect(completions, 1);
  });

  testWidgets('换宽后手指接管翻页，原动画结束不再写入旧目标', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300));
    final animation = pages.animateToPage(4, duration: const .new(milliseconds: 400), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    await tester.pumpWidget(frame(pages, 600));
    final finger = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await tester.pump(const .new(milliseconds: 500));
    expect(pages.page, closeTo(1, .001));
    await finger.up();
    await tester.pumpAndSettle();
    await animation;
    expect(pages.page, closeTo(1, .001));
  });

  testWidgets('新翻页请求接管后仍能随视口改宽，卸载时完成剩余请求', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(frame(pages, 300));
    final first = pages.animateToPage(4, duration: const .new(milliseconds: 400), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    final next = pages.animateToPage(3, duration: const .new(milliseconds: 400), curve: Curves.linear);
    await tester.pump();
    await first;
    await tester.pumpWidget(frame(pages, 600));
    await tester.pump(const .new(milliseconds: 200));
    expect(pages.page, closeTo(2, .001));
    await tester.pumpWidget(const SizedBox.shrink());
    await next;
    expect(pages.attached, isFalse);
  });

  testWidgets('builder 按初始页挂载，跳到远页只创建目标附近的内容并报告新页', (tester) async {
    final controller = PageDriver(initialPage: 420);
    addTearDown(controller.dispose);
    final mounted = <int>{};
    final changes = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: PageView.builder(
          itemCount: 1000,
          controller: controller,
          onPageChanged: changes.add,
          itemBuilder: (_, index) {
            mounted.add(index);
            return Div(key: ValueKey(index), child: 'page $index');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(420)), findsOneWidget);
    expect(changes, isEmpty);
    controller.jumpToPage(930);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(930)), findsOneWidget);
    expect(changes, [930]);
    expect(mounted, containsAll([420, 930]));
    expect(mounted.where((page) => page > 421 && page < 929), isEmpty);
  });

  for (final kind in <PointerDeviceKind>[.touch, .mouse, .trackpad]) {
    for (final axis in Axis.values) {
      for (final leading in [true, false]) {
        testWidgets('嵌套分页 ${kind.name} ${axis.name} leading=$leading：边缘起手交接后反拖仍归祖先', (tester) async {
          final (driver, pages, inner) = await _pumpPages(tester, axis);
          final edge = leading ? 0.0 : inner.maxScrollExtent;
          final sign = leading ? 1.0 : -1.0;
          Offset moved(double amount) => axis == .horizontal ? Offset(amount, 0) : Offset(0, amount);
          inner.jumpTo(edge);
          await tester.pump();
          final gesture = await _Input.start(tester, kind);
          await gesture.move(moved(sign * 36));
          await gesture.move(moved(sign * 60));
          expect((pages.offset - 300) * sign, lessThan(0));
          expect(inner.offset, edge);
          final beforeReverse = pages.offset;
          await gesture.move(moved(-sign * 12));
          expect(pages.offset, closeTo(beforeReverse + sign * 12, .01));
          expect(inner.offset, edge, reason: '已经让出的手势不能在反向时交还内层');
          for (var step = 0; step < 4; step++) {
            await gesture.move(moved(sign * 70));
          }
          await gesture.end();
          expect(driver.page, leading ? 0 : 2);
          expect(inner.offset, edge);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final axis in Axis.values) {
    for (final leading in [true, false]) {
      testWidgets('嵌套分页 ${axis.name} leading=$leading：途中撞边、继续外拖和反拖都锁定内层', (tester) async {
        final (_, pages, inner) = await _pumpPages(tester, axis);
        final edge = leading ? 0.0 : inner.maxScrollExtent;
        final sign = leading ? 1.0 : -1.0;
        Offset moved(double amount) => axis == .horizontal ? Offset(amount, 0) : Offset(0, amount);
        inner.jumpTo(edge + sign * 100);
        await tester.pump();
        final gesture = await _Input.start(tester, .touch);
        await gesture.move(moved(sign * 30));
        await gesture.move(moved(sign * 120));
        expect(inner.offset, closeTo(edge, .01));
        expect(pages.offset, 300, reason: '撞到边界的这笔余量不能推进祖先');
        await gesture.move(moved(sign * 40));
        expect(pages.offset, 300);
        await gesture.move(moved(-sign * 25));
        expect((inner.offset - edge) * sign, greaterThan(0));
        expect(pages.offset, 300);
        await gesture.end(cancel: true);
        expect(pages.offset, 300);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final leading in [true, false]) {
    testWidgets('嵌套分页 leading=$leading：边缘向内起手后再越界不会交接', (tester) async {
      final (_, pages, inner) = await _pumpPages(tester, .horizontal);
      final edge = leading ? 0.0 : inner.maxScrollExtent;
      final sign = leading ? 1.0 : -1.0;
      inner.jumpTo(edge);
      await tester.pump();
      final gesture = await _Input.start(tester, .touch);
      await gesture.move(Offset(-sign * 36, 0));
      await gesture.move(Offset(-sign * 50, 0));
      expect((inner.offset - edge) * sign, greaterThan(0));
      await gesture.move(Offset(sign * 130, 0));
      expect(inner.offset, edge);
      expect(pages.offset, 300);
      await gesture.end(fling: true);
      expect(pages.offset, 300, reason: '惯性同样不得在途中转给祖先');
      expect(tester.takeException(), isNull);
    });

    testWidgets('反向分页 leading=$leading：物理手指方向按真实 axisDirection 选择边缘', (tester) async {
      final (pages, _, inner) = await _pumpPages(tester, .horizontal, reverse: true);
      final edge = leading ? 0.0 : inner.maxScrollExtent;
      inner.jumpTo(edge);
      await tester.pump();
      final gesture = await _Input.start(tester, .touch);
      for (var step = 0; step < 6; step++) {
        await gesture.move(Offset(leading ? -70 : 70, 0));
      }
      await gesture.end();
      expect(pages.page, leading ? 0 : 2);
      expect(inner.offset, edge);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('嵌套分页第二指抬起不恢复竞争，主指取消后新手势可重新滚动内层', (tester) async {
    final (driver, pages, inner) = await _pumpPages(tester, .horizontal);
    final gesture = await _Input.start(tester, .touch);
    await gesture.move(Offset(36, 0));
    await gesture.move(Offset(50, 0));
    final second = await tester.startGesture(gesture.point, pointer: 87);
    await second.up();
    final beforeReverse = pages.offset;
    await gesture.move(Offset(-12, 0));
    expect(pages.offset, closeTo(beforeReverse + 12, .01));
    expect(inner.offset, 0);
    await gesture.end(cancel: true);
    expect(driver.page, 1);
    final next = await _Input.start(tester, .touch);
    await next.move(Offset(-36, 0));
    await next.move(Offset(-50, 0));
    expect(inner.offset, greaterThan(0));
    expect(driver.page, 1);
    await next.end(cancel: true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('嵌套分页不向显式禁止滚动的祖先交接', (tester) async {
    final (pages, _, inner) = await _pumpPages(tester, .horizontal, disabled: true);
    final gesture = await _Input.start(tester, .touch);
    await gesture.move(Offset(36, 0));
    await gesture.move(Offset(80, 0));
    await gesture.end();
    expect(pages.page, 1);
    expect(inner.offset, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('共享自定义 PageDriver 时只按当前分页的位置决定交接', (tester) async {
    final shared = PageDriver();
    final (pages, _, inner) = await _pumpPages(tester, .horizontal, shared: shared);
    final sibling = tester.state<ScrollState>(
      find.descendant(of: find.byKey(ValueKey('shared-sibling')), matching: find.byType(Scroll)),
    );
    shared.jumpToPage(1);
    expect(inner.offset, 300);
    expect(sibling.offset, 300);
    shared.jumpToPage(0);
    await tester.pump();
    final gesture = await _Input.start(tester, .touch);
    for (var step = 0; step < 6; step++) {
      await gesture.move(Offset(70, 0));
    }
    await gesture.end();
    expect(pages.page, 0);
    expect(inner.offset, 0);
    expect(sibling.offset, 0);
    expect(tester.takeException(), isNull);
  });

  for (final leading in [true, false]) {
    testWidgets('三层嵌套 leading=$leading：内层和中间分页都贴边时交给最外层，中间仍有行程时由中间接收', (tester) async {
      final outerPages = PageDriver(initialPage: 1);
      final middlePages = PageDriver(initialPage: leading ? 0 : 2);
      final inner = GlobalKey<ScrollState>();
      addTearDown(outerPages.dispose);
      addTearDown(middlePages.dispose);
      final list = KeyedSubtree(
        key: ValueKey('inner'),
        child: Scroll(
          key: inner,
          scrollAxis: .horizontal,
          physics: .clamp,
          children: [TestBox(width: 900, height: 300)],
        ),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: ScrollConfiguration(
            behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
            child: TestFrame(
              child: TestBox(
                width: 300,
                height: 300,
                child: PageView(
                  controller: outerPages,
                  physics: .clamp,
                  children: [
                    Div(style: Style(bgColor: Color(0xFF2196F3))),
                    PageView(
                      controller: middlePages,
                      physics: .clamp,
                      children: [
                        if (leading) list,
                        Div(style: Style(bgColor: Color(0xFFF44336))),
                        Div(style: Style(bgColor: Color(0xFFFFEB3B))),
                        if (!leading) list,
                      ],
                    ),
                    Div(style: Style(bgColor: Color(0xFF4CAF50))),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final edge = leading ? 0.0 : inner.currentState!.maxScrollExtent;
      final far = leading ? inner.currentState!.maxScrollExtent : 0.0;
      final sign = leading ? 1.0 : -1.0;
      final outer = tester.state<ScrollState>(find.byType(Scroll).first);
      final middle = tester.state<ScrollState>(find.byType(Scroll).at(1));
      final rest = middle.offset;

      inner.currentState!.jumpTo(edge);
      await tester.pump();
      final outward = await _Input.start(tester, .touch);
      await outward.move(Offset(sign * 36, 0));
      await outward.move(Offset(sign * 60, 0));
      expect((outer.offset - 300) * sign, lessThan(0), reason: '中间分页也贴边，继续交给最外层');
      expect(middle.offset, rest);
      expect(inner.currentState!.offset, edge);
      await outward.end(cancel: true);
      expect(outer.offset, 300);

      inner.currentState!.jumpTo(far);
      await tester.pump();
      final inward = await _Input.start(tester, .touch);
      await inward.move(Offset(-sign * 36, 0));
      await inward.move(Offset(-sign * 60, 0));
      expect((middle.offset - rest) * sign, greaterThan(0), reason: '中间分页在这个方向还有行程');
      expect(outer.offset, 300);
      expect(inner.currentState!.offset, far);
      await inward.end(cancel: true);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('分页的拖动经过上方协作方：贴边余量交给 post，反向由 pre 先收回，松手与取消分别结清', (tester) async {
    final driver = PageDriver();
    addTearDown(driver.dispose);
    final panel = _Panel();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: ScrollConfiguration(
          behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
          child: TestFrame(
            child: TestBox(
              width: 300,
              height: 300,
              child: NestedScroll(
                parent: panel,
                child: PageView(
                  key: ValueKey('inner'),
                  controller: driver,
                  scrollDirection: .vertical,
                  physics: .clamp,
                  children: [
                    for (final color in [Color(0xFFF44336), Color(0xFFFF9800), Color(0xFFFFEB3B)])
                      Div(style: Style(bgColor: color)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final pages = tester.state<ScrollState>(find.byType(Scroll));
    final gesture = await _Input.start(tester, .touch);
    await gesture.move(Offset(0, 30));
    await gesture.move(Offset(0, 50));
    // 第一页向起点方向没有行程，余量全部交给协作方。
    final pulled = panel.pulled;
    expect(pulled, inInclusiveRange(50, 80));
    expect(pages.offset, 0);

    await gesture.move(Offset(0, -20));
    expect(panel.pulled, pulled - 20);
    expect(pages.offset, 0);

    // 协作方收完之后，同一笔位移的余量才翻动分页。
    await gesture.move(Offset(0, -(pulled - 20) - 40));
    expect(panel.pulled, 0);
    expect(pages.offset, closeTo(40, .01));
    await gesture.end();
    expect(driver.page, 0);
    expect(panel.log, ['start', 'fling', 'end']);

    panel.log.clear();
    final canceled = await _Input.start(tester, .touch);
    await canceled.move(Offset(0, 40));
    await canceled.move(Offset(0, 40));
    expect(panel.pulled, greaterThan(0));
    await canceled.end(cancel: true);
    expect(panel.log, ['start', 'cancel', 'end'], reason: '取消不能被当作松手');
    expect(tester.takeException(), isNull);
  });

  for (final kind in <PointerDeviceKind>[.touch, .mouse, .trackpad]) {
    for (final leading in [true, false]) {
      // 旧 nested_test.dart:2873：先贴边，再连续向外拖动六笔，最后应翻页。
      testWidgets('旧 Tab 边缘翻页 ${kind.name} leading=$leading', (tester) async {
        final (pages, _, inner) = await _pump(tester, .horizontal);
        final edge = leading ? 0.0 : inner.currentState!.maxScrollExtent;
        inner.currentState!.jumpTo(edge);
        await tester.pump();
        final gesture = await _Input.start(tester, kind);
        for (var i = 0; i < 6; i++) {
          await gesture.move(Offset(leading ? 70 : -70, 0));
        }
        await gesture.end();
        expect(pages.page, leading ? 0 : 2);
        expect(tester.takeException(), isNull);
      });
    }
    for (final axis in Axis.values) {
      for (final leading in [false, true]) {
        testWidgets('旧契约 ${kind.name} ${axis.name} leading=$leading：途中锁定，新手势才让位', (tester) async {
          final (_, pages, inner) = await _pump(tester, axis);
          final edge = leading ? 0.0 : inner.currentState!.maxScrollExtent;
          final sign = leading ? -1.0 : 1.0;
          Offset drag(double delta) => axis == Axis.horizontal ? Offset(-delta, 0) : Offset(0, -delta);
          inner.currentState!.jumpTo(edge - sign * 100);
          await tester.pump();
          final start = inner.currentState!.offset;
          final outerStart = pages.offset;
          final gesture = await _Input.start(tester, kind);
          for (final delta in [30.0, 20.0, 20.0]) {
            await gesture.move(drag(sign * delta));
          }
          expect((inner.currentState!.offset - start) * sign, greaterThan(0));
          expect((edge - inner.currentState!.offset) * sign, greaterThan(0));
          await gesture.move(drag(sign * 90));
          expect(inner.currentState!.offset, closeTo(edge, .01));
          expect(pages.offset, outerStart, reason: '撞边界的同帧余量不能直接写入祖先');
          await gesture.move(drag(sign * 30));
          expect(pages.offset, outerStart, reason: '同手势后续输入也不能交给祖先');
          await gesture.move(drag(sign * 12), milliseconds: 600);
          expect(pages.offset, outerStart, reason: '停顿不等于新手势');
          await gesture.move(drag(-sign * 25));
          expect((edge - inner.currentState!.offset) * sign, greaterThan(0), reason: '回拖仍归原内层');
          expect(pages.offset, outerStart);
          await gesture.end(cancel: leading);
          expect(pages.offset, outerStart, reason: '结束或取消不得向祖先遗留惯性');

          inner.currentState!.jumpTo(edge);
          await tester.pump();
          final next = await _Input.start(tester, kind);
          for (final delta in [30.0, 20.0, 20.0]) {
            await next.move(drag(sign * delta));
          }
          expect((pages.offset - outerStart) * sign, greaterThan(0));
          expect(inner.currentState!.offset, closeTo(edge, .01));
          final beforeReverse = pages.offset;
          await next.move(drag(-sign * 12));
          expect(pages.offset, closeTo(beforeReverse - sign * 12, .01), reason: '新手势选定外层，反拖也不交还内层');
          expect(inner.currentState!.offset, closeTo(edge, .01));
          await next.end();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final leading in [false, true]) {
    testWidgets('旧契约 leading=$leading：识别起手方向选层，不能等反向 update 才决定', (tester) async {
      final (_, pages, inner) = await _pump(tester, .horizontal);
      final edge = leading ? 0.0 : inner.currentState!.maxScrollExtent;
      final sign = leading ? 1.0 : -1.0;
      inner.currentState!.jumpTo(edge);
      await tester.pump();
      final gesture = await _Input.start(tester, .touch);
      await gesture.move(Offset(sign * 36, 0));
      final before = pages.offset;
      await gesture.move(Offset(-sign * 16, 0));
      expect(inner.currentState!.offset, edge);
      expect(pages.offset, closeTo(before + sign * 16, .001));
      await gesture.end(cancel: true);
      expect(tester.takeException(), isNull);
    });

    testWidgets('旧契约 leading=$leading：内层仅剩一像素仍锁定，不将释放速度交给分页', (tester) async {
      final (_, pages, inner) = await _pump(tester, .horizontal);
      final edge = leading ? 0.0 : inner.currentState!.maxScrollExtent;
      final sign = leading ? 1.0 : -1.0;
      inner.currentState!.jumpTo(edge + sign);
      await tester.pump();
      final gesture = await _Input.start(tester, .touch);
      await gesture.move(Offset(sign * 36, 0));
      for (final amount in [32.0, 24.0]) {
        await gesture.move(Offset(sign * amount, 0));
        expect(inner.currentState!.offset, edge);
        expect(pages.offset, 300);
      }
      await gesture.end(fling: true);
      expect(pages.offset, 300);
      expect(tester.takeException(), isNull);
    });

    testWidgets('旧契约 leading=$leading：释放后惯性撞边界也不切页', (tester) async {
      final (_, pages, inner) = await _pump(tester, .horizontal);
      final edge = leading ? 0.0 : inner.currentState!.maxScrollExtent;
      final sign = leading ? 1.0 : -1.0;
      inner.currentState!.jumpTo(edge + sign * 220);
      await tester.pump();
      await tester.fling(find.byKey(ValueKey('inner')), Offset(sign * 60, 0), 1800);
      expect(inner.currentState!.offset, inExclusiveRange(0, inner.currentState!.maxScrollExtent));
      await tester.pumpAndSettle();
      expect(inner.currentState!.offset, closeTo(edge, .01));
      expect(pages.offset, 300);
      expect(tester.takeException(), isNull);
    });
  }
}
