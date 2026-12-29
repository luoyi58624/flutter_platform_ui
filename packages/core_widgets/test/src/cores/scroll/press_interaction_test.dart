import 'package:core_widgets/cores.dart' show Scroll, ScrollState, ScrollPhysics, NoScrollbar, EventEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/scroll.dart' show ScrollLayout;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/div_test_api.dart' show Div, RenderDiv, Style;

void main() {
  const center = Offset(200, 200);
  const color = Color(0xffe0e0e0);
  const pressed = Style(bgColor: color);
  const style = Style(
    width: 800,
    height: 6000,
    onTap: pressed,
    transition: [.field(.bgColor, .new(milliseconds: 150), Curves.linear)],
  );
  late GlobalKey<ScrollState> scroll;
  late Key row;
  late List<String> events;

  setUp(() {
    scroll = .new();
    row = UniqueKey();
    events = [];
  });

  Future<void> mount(
    WidgetTester tester, {
    Style declaration = style,
    bool single = false,
    bool free = false,
    bool enabled = true,
    bool pure = false,
    Widget Function(BuildContext, Widget)? builder,
    FocusNode? focus,
    bool cancelUp = false,
    ScrollPhysics physics = .clamp,
  }) async {
    final tile = Div(
      key: row,
      focusNode: focus,
      style: declaration,
      disabled: !enabled,
      event: pure
          ? null
          : .new(
              onPointerDown: (_) => events.add('down'),
              onTapUp: cancelUp ? (e) => e.eagerGesture(cancelSelfTap: true) : null,
              onTapCancel: (_) => events.add('cancel'),
              onTap: (_) => events.add('tap'),
            ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: single
            ? Scroll.single(key: scroll, physics: physics, scrollbar: const NoScrollbar(), child: tile)
            : Scroll(
                key: scroll,
                builder: builder,
                scrollAxis: free ? null : .vertical,
                physics: physics,
                scrollbar: const NoScrollbar(),
                children: [tile],
              ),
      ),
    );
  }

  // 与设置行相同：从无背景到不透明按压色。直接读提交给 RenderDiv 的颜色，不用 pressed 代替画面。
  double alpha(WidgetTester tester) =>
      tester.renderObject<RenderDiv>(find.byKey(row)).committedResolvedStyle.box.bgColor?.a ?? 0;

  Future<double> peak(WidgetTester tester) async {
    var max = alpha(tester);
    await tester.pump();
    // 只在进入区间采样，退出一帧走完。无动画的取消路径不空跑三十多帧。
    for (var i = 0; i < 15 && tester.hasRunningAnimations; i++) {
      await tester.pump(const .new(milliseconds: 10));
      final current = alpha(tester);
      if (current > max) max = current;
    }
    await tester.pump(const .new(milliseconds: 200));
    expect(alpha(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
    return max;
  }

  for (final ms in [0, 20, 99, 101, 180]) {
    testWidgets('静止时按下立即过渡，${ms}ms 松手不丢失动画也不推迟点击', (tester) async {
      await mount(tester, single: ms == 20);
      final finger = await tester.startGesture(center);
      if (ms > 0) {
        await tester.pump();
        await tester.pump(const .new(milliseconds: 16));
        expect(alpha(tester), closeTo(16 / 150, .01));
        await tester.pump(.new(milliseconds: ms - 16));
      }
      await finger.up();
      expect(events, ['down', 'tap']);
      expect(await peak(tester), ms == 180 ? 1 : inInclusiveRange(.69, .78));
    });
  }

  testWidgets('起滑接管尚未播完的按压，直接退回，不补足进入进度', (tester) async {
    await mount(tester);
    final finger = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 20));
    expect(alpha(tester), greaterThan(0));
    await finger.moveBy(const .new(0, -60));
    await finger.moveBy(const .new(0, -30));
    await finger.cancel();
    expect(events, ['down', 'cancel']);
    expect(scroll.currentState!.offset, greaterThan(0));
    expect(await peak(tester), lessThan(.2));
  });

  Future<TestGesture> touchFling(WidgetTester tester, {int after = 620}) async {
    await tester.fling(find.byType(Scroll), const .new(0, -120), 2000);
    await tester.pump();
    await tester.pump(.new(milliseconds: after));
    final state = scroll.currentState!;
    expect(state.isFlinging, isTrue);
    expect(state.velocity, after == 32 ? greaterThan(1000) : inExclusiveRange(0, 240));
    events.clear();
    return tester.startGesture(center);
  }

  for (final drag in [false, true]) {
    testWidgets('低速滑行按住超过旧截止时间也不自行点亮，${drag ? "续拖取消" : "轻点只反馈一次"}', (tester) async {
      await mount(tester);
      final finger = await touchFling(tester);
      expect(events, ['down']);
      await tester.pump(const .new(milliseconds: 120));
      await tester.pump(const .new(milliseconds: 20));
      expect(alpha(tester), 0);
      if (drag) {
        await finger.moveBy(const .new(0, -60));
        await finger.moveBy(const .new(0, -60));
      }
      await finger.up();
      expect(events, ['down', drag ? 'cancel' : 'tap']);
      expect(await peak(tester), drag ? 0 : inInclusiveRange(.69, .78));
    });
  }

  testWidgets('高速按停只命中视口，下一次轻点才响应', (tester) async {
    await mount(tester);
    final finger = await touchFling(tester, after: 32);
    await finger.up();
    expect(events, isEmpty);
    expect(await peak(tester), 0);
    await tester.tapAt(center);
    expect(events, ['down', 'tap']);
    expect(await peak(tester), greaterThanOrEqualTo(.69));
  });

  testWidgets('慢速小扫动没有快速甩动历史，按停与真正减速末段不同', (tester) async {
    await mount(tester);
    await tester.fling(find.byType(Scroll), const .new(0, -45), 180);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 16));
    expect(scroll.currentState!.velocity, inExclusiveRange(0, 240));
    events.clear();
    await tester.tapAt(center);
    expect(events, isEmpty);
    expect(await peak(tester), 0);
  });

  testWidgets('打断快速甩动再小幅滑动，保留上一次甩动的交互资格', (tester) async {
    await mount(tester);
    final viewport = find.byType(Scroll);
    await tester.fling(viewport, const .new(0, -120), 2000);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 32));
    expect(scroll.currentState!.velocity, greaterThan(1000));
    await tester.fling(viewport, const .new(0, -45), 180);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 16));
    expect(scroll.currentState!.velocity, inExclusiveRange(0, 240));
    events.clear();
    await tester.tapAt(center);
    expect(events, ['down', 'tap']);
    expect(await peak(tester), inInclusiveRange(.69, .78));
  });

  testWidgets('直接按住跨过最低进度，松手后立即从当前颜色退出', (tester) async {
    await mount(tester);
    final finger = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    final before = alpha(tester);
    expect(before, closeTo(.8, .01));
    await finger.up();
    await tester.pump(const .new(milliseconds: 10));
    expect(alpha(tester), lessThan(before));
    await tester.pumpAndSettle();
    expect(alpha(tester), 0);
  });

  for (final reason in ['超时', '净位移', '新命令', '换窗', '禁用', '取消', 'TapUp 放弃']) {
    testWidgets('低速候选被$reason打断，不补亮也不触发点击', (tester) async {
      await mount(tester, cancelUp: reason == 'TapUp 放弃');
      final finger = await touchFling(tester);
      switch (reason) {
        case '净位移':
          await finger.moveBy(const .new(9, 0), timeStamp: const .new(milliseconds: 80));
        case '新命令':
          scroll.currentState!.jumpTo(800);
        case '换窗':
          await mount(tester, single: true);
        case '禁用':
          await mount(tester, enabled: false);
      }
      if (reason == '取消') {
        await finger.cancel();
      } else {
        await finger.up(timeStamp: reason == '超时' ? kLongPressTimeout : const .new(milliseconds: 160));
      }
      expect(events, isNot(contains('tap')));
      expect(await peak(tester), 0);
    });
  }

  testWidgets('滑行按停时的焦点与反馈同时等待，拖动不抢焦点', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await mount(tester, focus: focus);
    for (final drag in [true, false]) {
      await tester.fling(find.byType(Scroll), const .new(0, -120), 2000);
      await tester.pump();
      focus.unfocus();
      await tester.pump(const .new(milliseconds: 620));
      final finger = await tester.startGesture(center);
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      if (drag) await finger.moveBy(const .new(0, -50));
      await finger.up();
      await tester.pumpAndSettle();
      expect(focus.hasFocus, !drag);
    }
  });

  testWidgets('纯样式自由平移视口的低速轻点也能播完，无业务回调', (tester) async {
    await mount(tester, pure: true, free: true);
    expect(tester.getRect(find.byKey(row)).contains(center), isTrue);
    final finger = await touchFling(tester);
    expect(EventEngin.of(tester.renderObject(find.byKey(row)))!.pressed, isTrue);
    await finger.up();
    expect(events, isEmpty);
    expect(await peak(tester), inInclusiveRange(.69, .78));
  });

  testWidgets('自由平移只有副轴滑行，停下两轴只确认一次', (tester) async {
    await mount(
      tester,
      free: true,
      declaration: const .new(
        width: 6000,
        height: 6000,
        onTap: pressed,
        transition: [.field(.bgColor, .new(milliseconds: 150), Curves.linear)],
      ),
    );
    await tester.fling(find.byType(Scroll), const .new(-120, 0), 2000);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 620));
    expect(scroll.currentState!.offset2D.dx, isPositive);
    expect(scroll.currentState!.offset2D.dy, 0);
    events.clear();
    final finger = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    expect(alpha(tester), 0);
    await finger.up();
    expect(events, ['down', 'tap']);
    expect(await peak(tester), inInclusiveRange(.69, .78));
  });

  testWidgets('滑行中的固定工具栏不是正文，仍立即响应', (tester) async {
    final bar = UniqueKey();
    await mount(
      tester,
      builder: (context, viewport) => Column(
        children: [
          Div(
            key: bar,
            style: const .new(width: 800, height: 64, onTap: pressed),
            event: .new(onTap: (_) => events.add('bar')),
          ),
          Expanded(child: viewport),
        ],
      ),
    );
    await tester.fling(find.byType(Scroll), const .new(0, -120), 2000);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 620));
    expect(scroll.currentState!.velocity, inExclusiveRange(0, 240));
    events.clear();
    final finger = await tester.startGesture(tester.getCenter(find.byKey(bar)));
    expect(tester.renderObject<RenderDiv>(find.byKey(bar)).committedResolvedStyle.box.bgColor, color);
    await finger.up();
    expect(events, ['bar']);
    await tester.pumpAndSettle();
  });

  testWidgets('动画完成前释放指针，连续两次点击不停顿也没有残留计时器', (tester) async {
    await mount(tester);
    final input = EventEngin.of(tester.renderObject(find.byKey(row)))!;
    await tester.tapAt(center);
    expect(input.pressed, isFalse);
    expect(input.pressVisible, isFalse);
    expect(input.debugRetainedStates, isEmpty);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 30));
    final first = alpha(tester);
    await tester.tapAt(center);
    expect(alpha(tester), first);
    await tester.pump(const .new(milliseconds: 20));
    expect(alpha(tester), greaterThan(first));
    expect(events, ['down', 'tap', 'down', 'tap']);
    expect(await peak(tester), inInclusiveRange(.69, .78));
  });

  testWidgets('设置页的默认 ease 按缓动进度退出，不是等待 70% 时长', (tester) async {
    await mount(
      tester,
      declaration: const .new(height: 6000, onTap: pressed, transition: [.field(.bgColor, .new(milliseconds: 150))]),
    );
    await tester.tapAt(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 65));
    final max = alpha(tester);
    expect(max, inInclusiveRange(.7, .8));
    await tester.pump(const .new(milliseconds: 20));
    expect(alpha(tester), lessThan(max));
    await tester.pumpAndSettle();
    expect(alpha(tester), 0);
  });

  testWidgets('松手后换声明、新禁用、撤下节点均不能再点亮旧颜色', (tester) async {
    await mount(tester);
    await tester.tapAt(center);
    await mount(tester, enabled: false);
    expect(await peak(tester), 0);
    await mount(tester);
    await tester.tapAt(center);
    await mount(tester, declaration: const .new(height: 6000, bgColor: .new(0xff804020)));
    await tester.pumpAndSettle();
    expect(tester.renderObject<RenderDiv>(find.byKey(row)).committedResolvedStyle.box.bgColor, const Color(0xff804020));
    await mount(tester);
    await tester.tapAt(center);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('鼠标不应用触摸动画的最低进度', (tester) async {
    await mount(tester);
    final mouse = await tester.startGesture(center, kind: PointerDeviceKind.mouse);
    await mouse.up();
    expect(events, ['down', 'tap']);
    expect(await peak(tester), 0);
  });

  testWidgets('直接按下已启动过渡，TapUp 放弃点击不补足进度', (tester) async {
    await mount(tester, cancelUp: true);
    final finger = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 20));
    expect(alpha(tester), greaterThan(0));
    await finger.up();
    expect(events, ['down', 'cancel']);
    expect(await peak(tester), lessThan(.2));
  });

  testWidgets('按压进入和普通样式变化独立，快慢两个字段按各自进度退出', (tester) async {
    await mount(
      tester,
      declaration: const .new(
        height: 6000,
        opacity: 1,
        onTap: .new(bgColor: color, opacity: .5),
        transition: [
          .field(.bgColor, .new(milliseconds: 200), Curves.linear),
          .field(.opacity, .new(milliseconds: 100), Curves.linear),
        ],
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(row));
    await tester.tapAt(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 75));
    final faint = render.committedResolvedStyle.box.opacity;
    expect(faint, closeTo(.625, .01));
    await tester.pump(const .new(milliseconds: 70));
    expect(render.committedResolvedStyle.box.opacity, greaterThan(.625));
    expect(alpha(tester), closeTo(.725, .01));
    await tester.pumpAndSettle();
    expect(alpha(tester), 0);
    expect(render.committedResolvedStyle.box.opacity, 1);
  });
}
