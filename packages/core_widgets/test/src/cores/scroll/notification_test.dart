import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter_test/flutter_test.dart';

class _NoEdge extends Components {
  const _NoEdge();

  @override
  Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  get overscrollBuilder => null;
}

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  Widget host(Widget child) => EventEngin.root(
    child: Directionality(
      textDirection: .ltr,
      child: Center(child: SizedBox(width: 300, height: 200, child: child)),
    ),
  );

  // 初始窗口 300，变宽后最大行程 690；同一实测中的 X 是候选值，不是多次滚动。
  for (final (steps, expected) in <(List<double>, double)>[
    ([], 0),
    ([200], 200),
    ([100, 200], 200),
    ([100, 0], 0),
    ([1200, 1500], 690),
  ]) {
    testWidgets('同一次布局修订横向目标只提交一次净位移：$steps', (tester) async {
      final key = GlobalKey<ScrollState>();
      final moves = <(double, double?)>[];
      final flow = <Type>[];
      final reads = <double>[];
      final commands = <Future<void>>[];
      var issued = false;
      Widget page(bool change) => host(
        OverflowBox(
          minWidth: change ? 310 : 300,
          maxWidth: change ? 310 : 300,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.axis != .horizontal) return false;
              flow.add(n.runtimeType);
              if (n is ScrollUpdateNotification) moves.add((n.metrics.pixels, n.scrollDelta));
              return false;
            },
            child: Scroll(
              key: key,
              overflowX: true,
              physics: .clamp,
              scrollbar: const NoScrollbar(),
              children: [
                LayoutBuilder(
                  builder: (context, _) {
                    if (change && !issued) {
                      issued = true;
                      for (final x in steps) {
                        commands.add(Scroll.of(context).scrollTo(x: x));
                      }
                    }
                    return const SizedBox(width: 1000, height: 2000);
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(page(false));
      final state = key.currentState!;
      state.offset2DListenable.addListener(() => reads.add(state.offset2D.dx));
      await tester.pumpWidget(page(true));
      expect(issued, isTrue);
      expect(commands, hasLength(steps.length));
      await Future.wait(commands);
      expect(state.dimensionsOf(.horizontal)?.max, 690);
      expect(state.offset2D.dx, expected);
      expect(reads, expected == 0 ? isEmpty : equals([expected]));
      expect(moves, expected == 0 ? isEmpty : equals([(expected, expected)]));
      expect(
        flow,
        expected == 0 ? isEmpty : equals([ScrollStartNotification, ScrollUpdateNotification, ScrollEndNotification]),
      );
    });
  }

  for (final stop in [true, false]) {
    testWidgets('测量命令被同轴${stop ? '停止' : '接管'}后不补发旧终点，静默收缩不报移动', (tester) async {
      final key = GlobalKey<ScrollState>();
      final updates = <(Axis, double, double?)>[];
      late Future<void> first;
      var issued = false;
      Widget page(double width) => host(
        NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            updates.add((n.metrics.axis, n.metrics.pixels, n.scrollDelta));
            return false;
          },
          child: Scroll(
            key: key,
            overflowX: true,
            scrollbar: const NoScrollbar(),
            children: [
              LayoutBuilder(
                builder: (context, _) {
                  if (width == 900 && !issued) {
                    issued = true;
                    final s = Scroll.of(context);
                    first = s.scrollTo(x: 120);
                    s.stop(axis: .horizontal);
                    if (!stop) s.scrollTo(x: 200);
                  }
                  return SizedBox(width: width, height: 1000);
                },
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(page(1000));
      await tester.pumpWidget(page(900));
      await first;
      expect(updates, stop ? isEmpty : equals([(Axis.horizontal, 200.0, 80.0)]));
      updates.clear();
      await tester.pumpWidget(page(350));
      expect(key.currentState!.offset2D.dx, 50);
      expect(updates, isEmpty);
    });
  }

  testWidgets('三种视口嵌套仅各计一次深度，双轴、装饰器、兄弟与截断相互独立', (tester) async {
    final a = GlobalKey<ScrollState>(),
        b = GlobalKey<ScrollState>(),
        c = GlobalKey<ScrollState>(),
        d = GlobalKey<ScrollState>();
    final moves = <(ScrollState, int)>[];
    final sizes = <(ScrollState, int, Axis)>[];
    var intercept = false;
    Widget inner(GlobalKey<ScrollState> key) => SizedBox(
      height: 120,
      child: Scroll.single(key: key, scrollbar: const NoScrollbar(), child: const SizedBox(height: 900)),
    );
    await tester.pumpWidget(
      host(
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) {
            sizes.add((Scroll.of(n.context), n.depth, n.metrics.axis));
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollUpdateNotification) moves.add((Scroll.of(n.context!), n.depth));
              return false;
            },
            child: Scroll(
              key: a,
              overflowX: true,
              scrollbar: const NoScrollbar(),
              builder: (_, v) => Padding(padding: const .all(1), child: v),
              children: [
                SizedBox(
                  height: 140,
                  width: 400,
                  child: Scroll.viewport(
                    key: b,
                    overflowX: true,
                    scrollbar: const NoScrollbar(),
                    viewportBuilder: (_, _) =>
                        NotificationListener<ScrollNotification>(onNotification: (n) => intercept, child: inner(c)),
                  ),
                ),
                inner(d),
              ],
            ),
          ),
        ),
      ),
    );
    final x = a.currentState!, y = c.currentState!, z = d.currentState!;
    expect(
      sizes,
      unorderedEquals([(x, 0, Axis.horizontal), (x, 0, Axis.vertical), (y, 2, Axis.vertical), (z, 1, Axis.vertical)]),
    );
    x.jumpTo(10);
    y.jumpTo(20);
    z.jumpTo(30);
    expect(moves, [(x, 0), (y, 2), (z, 1)]);
    intercept = true;
    y.jumpTo(50);
    expect(moves.length, 3);
  });

  testWidgets('双轴命令只发布完整坐标，保留各轴快照；监听同步接管后不重复发旧轴', (tester) async {
    final key = GlobalKey<ScrollState>();
    final changes = <ScrollUpdateNotification>[];
    final order = <Type>[];
    await tester.pumpWidget(
      host(
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            order.add(n.runtimeType);
            if (n is ScrollUpdateNotification) {
              final state = Scroll.of(n.context!);
              expect(state, same(key.currentState));
              expect(state.offset2DListenable.value, state.offset2D);
              expect(n.metrics.pixels, n.metrics.axis == .horizontal ? state.offset2D.dx : state.offset);
              changes.add(n);
            }
            return false;
          },
          child: Scroll.single(key: key, overflowX: true, child: const SizedBox(width: 800, height: 1000)),
        ),
      ),
    );
    final state = key.currentState!;
    final plane = state.offset2DListenable;
    final seen = <Offset>[];
    plane.addListener(() => seen.add(plane.value));
    state.offsetListenable.addListener(() {
      expect(plane.value, state.offset2D);
      if (state.offset == 180) state.jumpTo(205);
    });
    await state.scrollTo(x: 50, y: 70);
    expect(seen, [const Offset(50, 70)]);
    expect(changes.map((n) => n.scrollDelta), unorderedEquals([50, 70]));
    expect(order, [
      for (var i = 0; i < 2; i++) ...[ScrollStartNotification, ScrollUpdateNotification, ScrollEndNotification],
    ]);
    order.clear();
    await state.scrollTo(x: 50, y: 70);
    expect(order, isEmpty);
    await state.scrollTo(x: 120, y: 180);
    expect(seen.last, const Offset(120, 205));
    expect(changes.map((n) => n.metrics.pixels), unorderedEquals([50, 70, 120, 205]));
    expect(changes.every((n) => n.dragDetails == null), isTrue);
  });

  testWidgets('一次拖动转惯性保持同一活动，手势方向在结束时恢复 idle', (tester) async {
    final events = <ScrollNotification>[];
    await tester.pumpWidget(
      host(
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            events.add(n);
            return false;
          },
          child: const Scroll.single(physics: .clamp, child: SizedBox(height: 3000)),
        ),
      ),
    );
    await tester.fling(find.byType(Scroll), const .new(0, -110), 1200);
    await tester.pumpAndSettle();
    expect(events.whereType<ScrollStartNotification>(), hasLength(1));
    expect(events.whereType<ScrollUpdateNotification>().length, greaterThan(1));
    expect(events.whereType<ScrollEndNotification>(), hasLength(1));
    expect(events.whereType<UserScrollNotification>().map((n) => n.direction), [
      ScrollDirection.reverse,
      ScrollDirection.idle,
    ]);
  });

  testWidgets('同步接管双轴动画启动后两条旧轨迹都不重启，跳转不报告短暂忙碌', (tester) async {
    final key = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      host(Scroll.single(key: key, overflowX: true, child: const SizedBox(width: 800, height: 900))),
    );
    final state = key.currentState!;
    final active = <bool>[];
    state.isScrolling.addListener(() {
      active.add(state.isScrolling.value);
      if (active.length == 1) state.scrollTo(x: 25, y: 35);
    });
    state.jumpTo(10);
    expect(active, isEmpty);
    final task = state.scrollTo(x: 100, y: 200, duration: const .new(seconds: 1));
    await tester.pumpAndSettle();
    await task;
    expect(state.offset2D, const Offset(25, 35));
    expect(active, [true, false]);
  });

  for (final single in [false, true]) {
    testWidgets('运动中切换构造按原快照结束一次，single=$single', (tester) async {
      final key = GlobalKey<ScrollState>();
      final sessions = <(Type, Axis, double, double)>[];
      Widget frame(bool box) => host(
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n is ScrollStartNotification || n is ScrollEndNotification) {
              final m = n.metrics;
              sessions.add((n.runtimeType, m.axis, m.maxScrollExtent, m.pixels));
            }
            return false;
          },
          child: box
              ? Scroll.single(key: key, child: const SizedBox(height: 1400))
              : Scroll(key: key, children: const [SizedBox(height: 900)]),
        ),
      );
      await tester.pumpWidget(frame(single));
      final state = key.currentState!;
      final motion = state.animateTo(500, duration: const .new(seconds: 1), curve: Curves.linear);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      final end = state.offset;
      final max = state.maxScrollExtent;
      await tester.pumpWidget(frame(!single));
      await motion;
      expect(key.currentState, same(state));
      expect(state.maxScrollExtent, isNot(max));
      expect(state.isScrolling.value, isFalse);
      expect(sessions.map((e) => e.$1), [ScrollStartNotification, ScrollEndNotification]);
      expect(sessions.last, (ScrollEndNotification, Axis.vertical, max, end));
      state.jumpTo(100);
      expect(sessions.length, 4);
      expect(sessions.last, (ScrollEndNotification, Axis.vertical, state.maxScrollExtent, 100));
    });

    testWidgets('装饰器仅移接正文保留运动，撤下当帧清空尺寸并拒绝隐藏定位，single=$single', (tester) async {
      final key = GlobalKey<ScrollState>();
      final mode = ValueNotifier(0);
      addTearDown(mode.dispose);
      Widget wrap(BuildContext context, Widget viewport) => ValueListenableBuilder(
        valueListenable: mode,
        builder: (_, value, _) => switch (value) {
          0 => viewport,
          1 => RepaintBoundary(child: viewport),
          _ => const SizedBox.shrink(),
        },
      );
      const child = SizedBox(height: 1500);
      final sessions = <(Type, double, double)>[];
      await tester.pumpWidget(
        host(
          NotificationListener<ScrollNotification>(
            onNotification: (n) {
              expect(n.depth, 0);
              expect(Scroll.of(n.context!), same(key.currentState));
              if (n is ScrollStartNotification || n is ScrollEndNotification) {
                sessions.add((n.runtimeType, n.metrics.pixels, n.metrics.maxScrollExtent));
              }
              return false;
            },
            child: single
                ? Scroll.single(key: key, builder: wrap, child: child)
                : Scroll(key: key, builder: wrap, children: const [child]),
          ),
        ),
      );
      final state = key.currentState!;
      final seen = <double?>[];
      state.dimensions.addListener(() => seen.add(state.dimensions.value?.max));
      state.jumpTo(90);
      sessions.clear();
      final motion = state.animateTo(600, duration: const .new(seconds: 1), curve: Curves.linear);
      mode.value = 1;
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      expect(sessions, [(ScrollStartNotification, 90, 1300)]);
      expect(state.isScrolling.value, isTrue);
      expect(seen, isEmpty);
      mode.value = 2;
      await tester.pump();
      expect(state.hasDimensions, isFalse);
      expect(state.dimensions.value, isNull);
      expect(state.isScrolling.value, isFalse);
      await motion;
      state.jumpTo(500);
      expect(state.offset, 141);
      mode.value = 0;
      await tester.pump();
      expect(state.offset, 141);
      expect(sessions, [(ScrollStartNotification, 90, 1300), (ScrollEndNotification, 141, 1300)]);
      expect(seen, [null, 1300]);
    });
  }

  testWidgets('活动期间换主轴用原轴结束，不能冒出没有起点的横向 End', (tester) async {
    final key = GlobalKey<ScrollState>();
    final events = <(Type, Axis)>[];
    Widget build(Axis axis) => host(
      NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollStartNotification || n is ScrollEndNotification) events.add((n.runtimeType, n.metrics.axis));
          return false;
        },
        child: Scroll.single(key: key, scrollAxis: axis, child: const SizedBox(width: 800, height: 900)),
      ),
    );
    await tester.pumpWidget(build(.vertical));
    final task = key.currentState!.animateTo(250, duration: const .new(seconds: 1));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    await tester.pumpWidget(build(.horizontal));
    await task;
    expect(events, [(ScrollStartNotification, Axis.vertical), (ScrollEndNotification, Axis.vertical)]);
  });

  testWidgets('移接后物理轴监听仍读到最终尺寸；失效通知不在祖先构建中触发', (tester) async {
    final key = GlobalKey<ScrollState>();
    final view = Scroll.single(key: key, overflowX: true, child: const SizedBox(width: 800, height: 900));
    await tester.pumpWidget(host(view));
    final state = key.currentState!;
    final x = state.dimensionsListenableOf(.horizontal);
    final seen = <double?>[];
    x.addListener(() {
      expect(SchedulerBinding.instance.schedulerPhase, isNot(SchedulerPhase.persistentCallbacks));
      expect(x.value, state.dimensionsOf(.horizontal));
      seen.add(x.value?.max);
    });
    await tester.pumpWidget(host(RepaintBoundary(child: view)));
    expect(state.dimensionsListenableOf(.horizontal), same(x));
    expect(seen, isNot(contains(null)));
    await tester.pumpWidget(host(const SizedBox()));
    expect(seen.last, isNull);
  });

  testWidgets('硬边界只报告未被效果消耗的手势余量，定位夹断不算越界', (tester) async {
    final key = GlobalKey<ScrollState>();
    final excess = <double>[];
    Components.instance = const _NoEdge();
    await tester.pumpWidget(
      host(
        NotificationListener<OverscrollNotification>(
          onNotification: (n) {
            excess.add(n.overscroll);
            return false;
          },
          child: Scroll.single(key: key, physics: .clamp, child: const SizedBox(height: 900)),
        ),
      ),
    );
    key.currentState!.jumpTo(-20);
    expect(excess, isEmpty);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
    await gesture.moveBy(const .new(0, 40));
    excess.clear();
    await gesture.moveBy(const .new(0, 32));
    expect(excess, [-32]);
    await gesture.up();
  });
}
