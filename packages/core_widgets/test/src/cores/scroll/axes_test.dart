import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/src/cores/scroll/viewport.dart' show VirtualViewport;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  late GlobalKey<ScrollState> key;
  setUp(() => key = GlobalKey<ScrollState>());

  Widget host(Widget scroll) => EventEngin.root(
    child: Directionality(
      textDirection: .ltr,
      child: Center(child: SizedBox(width: 300, height: 500, child: scroll)),
    ),
  );

  Widget page({Axis? axis = .vertical, bool x = false, bool y = false, double width = 500, bool keyboard = false}) =>
      host(
        Scroll(
          key: key,
          scrollAxis: axis,
          overflowX: x,
          overflowY: y,
          primary: keyboard,
          physics: .clamp,
          scrollbar: const NoScrollbar(),
          children: [SizedBox(width: width, height: 1000, key: const ValueKey('body'))],
        ),
      );

  testWidgets('外层监听按深度选取最近宿主的真实位移，两轴共用该 State，布局修正不伪造滚动', (tester) async {
    final inner = GlobalKey<ScrollState>();
    final moves = <Axis>[], sizes = <Axis>[];
    Widget mount(double width) => host(
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          if (n.depth != 0) return false;
          final state = Scroll.of(n.context);
          expect(state, same(key.currentState));
          expect(state.dimensionsOf(n.metrics.axis), isNotNull);
          sizes.add(n.metrics.axis);
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.depth != 0 || n is! ScrollUpdateNotification) return false;
            final state = Scroll.of(n.context!);
            expect(state, same(key.currentState));
            expect(state.offset2DListenable.value, state.offset2D);
            moves.add(n.metrics.axis);
            return false;
          },
          child: Scroll(
            key: key,
            overflowX: true,
            scrollbar: const NoScrollbar(),
            children: [
              SizedBox(
                width: width,
                height: 800,
                child: Scroll(key: inner, scrollbar: const NoScrollbar(), children: [const SizedBox(height: 1200)]),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(mount(500));
    final state = key.currentState!;
    expect(sizes, unorderedEquals(Axis.values));
    expect(moves, isEmpty);
    inner.currentState!.jumpTo(120);
    expect(inner.currentState!.offset, 120);
    expect(moves, isEmpty);
    await state.scrollTo(x: 50, y: 80);
    expect(moves, unorderedEquals(Axis.values));
    moves.clear();
    sizes.clear();
    await tester.pumpWidget(mount(310));
    expect(state.offset2D, const Offset(10, 80));
    expect(moves, isEmpty);
    expect(sizes, [Axis.horizontal]);
  });

  Widget observed(void Function(ScrollState, Axis) onScroll, {Axis axis = .vertical, bool cross = true}) => host(
    NotificationListener<ScrollNotification>(
      onNotification: (event) {
        if (event.depth != 0 || event is! ScrollUpdateNotification) return false;
        final state = Scroll.of(event.context!);
        final axis = event.metrics.axis;
        expect(state, same(key.currentState));
        expect(event.metrics.pixels, axis == .horizontal ? state.offset2D.dx : state.offset2D.dy);
        expect(state.offset2DListenable.value, state.offset2D);
        onScroll(state, axis);
        return false;
      },
      child: Scroll(
        key: key,
        scrollAxis: axis,
        overflowX: cross,
        overflowY: cross,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [const SizedBox(width: 3000, height: 3000)],
      ),
    ),
  );

  testWidgets('主轴监听同步跳转时丢弃过期的祖先事件，不重复报告新终点', (tester) async {
    final offsets = <double>[], updates = <double>[];
    await tester.pumpWidget(observed((state, _) => updates.add(state.offset), cross: false));
    final state = key.currentState!;
    state.offsetListenable.addListener(() {
      offsets.add(state.offsetListenable.value);
      if (state.offset == 1200) state.jumpTo(40);
    });
    state.jumpTo(1200);
    expect(offsets, [1200, 40]);
    expect(updates, [40]);
    expect(state.offset, 40);
  });

  for (final axis in Axis.values) {
    testWidgets('立即 XY 命令同步提交一次完整坐标，祖先仍按变化轴接收事件：${axis.name}', (tester) async {
      final events = <(Axis, Offset)>[];
      await tester.pumpWidget(observed((state, axis) => events.add((axis, state.offset2D)), axis: axis));
      final state = key.currentState!;
      final main = state.offsetListenable, plane = state.offset2DListenable;
      final xy = <Offset>[], duringMain = <(Offset, Offset)>[];
      plane.addListener(() => xy.add(plane.value));
      main.addListener(() => duringMain.add((state.offset2D, plane.value)));
      final pending = state.scrollTo(x: 100, y: 200);
      const end = Offset(100, 200);
      expect(xy, [end]);
      expect(duringMain, [(end, end)]);
      expect(events, [(axis, end), (flipAxis(axis), end)]);
      await pending;
      await state.scrollTo(x: 100, y: 200);
      expect(xy, [end]);
      expect(events, hasLength(2));
      await state.scrollTo(x: 5000, y: 200);
      expect(xy, [end, const Offset(2700, 200)]);
      expect(events.last, (Axis.horizontal, const Offset(2700, 200)));
      expect(events, hasLength(3));
    });
  }

  testWidgets('二维监听接管副轴后只撤销该轴的过期事件，旧命令不再写回', (tester) async {
    final events = <Axis>[], xy = <Offset>[];
    await tester.pumpWidget(observed((_, axis) => events.add(axis)));
    final state = key.currentState!;
    final plane = state.offset2DListenable;
    plane.addListener(() {
      xy.add(plane.value);
      if (plane.value == const Offset(100, 200)) state.scrollTo(x: 40);
    });
    await state.scrollTo(x: 100, y: 200);
    expect(xy, [const Offset(100, 200), const Offset(40, 200)]);
    expect(events, unorderedEquals(Axis.values));
    expect(state.offset2D, const Offset(40, 200));
  });

  testWidgets('单轴立即命令同步发布，不合并或中止另一轴独立动画', (tester) async {
    await tester.pumpWidget(observed((_, _) {}));
    final state = key.currentState!;
    final plane = state.offset2DListenable;
    final xy = <Offset>[];
    plane.addListener(() => xy.add(plane.value));
    final motion = state.scrollTo(y: 400, duration: const .new(milliseconds: 400), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    expect(xy, [const Offset(0, 100)]);
    final immediate = state.scrollTo(x: 70);
    expect(xy.last, const Offset(70, 100));
    expect(state.isScrolling.value, isTrue);
    await immediate;
    await tester.pump(const .new(milliseconds: 100));
    expect(xy.last, const Offset(70, 200));
    await tester.pumpAndSettle();
    await motion;
    expect(xy.last, const Offset(70, 400));
  });

  testWidgets('一份 PageStorage 按屏幕 x/y 恢复两轴，换主轴不会把坐标互换', (tester) async {
    final bucket = PageStorageBucket();
    Widget mount(Axis axis) => host(
      PageStorage(
        bucket: bucket,
        child: KeyedSubtree(
          key: const PageStorageKey('plane'),
          child: Scroll(
            key: key,
            scrollAxis: axis,
            overflowX: true,
            overflowY: true,
            scrollbar: const NoScrollbar(),
            children: [const SizedBox(width: 800, height: 1200)],
          ),
        ),
      ),
    );
    await tester.pumpWidget(mount(.vertical));
    await key.currentState!.scrollTo(x: 130, y: 370);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(mount(.horizontal));
    expect(key.currentState!.offset2D, const Offset(130, 370));
    expect(key.currentState!.offset, 130);
  });

  testWidgets('单轴换主轴只带走一次逻辑位移，副轴停用再启用不复用旧像素', (tester) async {
    await tester.pumpWidget(page());
    final state = key.currentState!..jumpTo(120);
    final y = state.dimensionsListenableOf(.vertical);
    await tester.pumpWidget(page(axis: .horizontal, y: true));
    expect(key.currentState, same(state));
    expect(state.offset2D, const Offset(120, 0));
    await state.scrollTo(y: 85);
    await tester.pumpWidget(page(axis: .horizontal));
    expect(y.value, isNull);
    await tester.pumpWidget(page(axis: .horizontal, y: true));
    expect(state.dimensionsListenableOf(.vertical), same(y));
    expect(y.value, state.dimensionsOf(.vertical));
    expect(state.offset2DListenable.value, const Offset(120, 0));
  });

  testWidgets('动画中换轴会在帧尾通知停止，不在 build 中回调外层监听者', (tester) async {
    await tester.pumpWidget(page(x: true));
    final state = key.currentState!;
    final phases = <SchedulerPhase>[];
    state.isScrolling.addListener(() => phases.add(SchedulerBinding.instance.schedulerPhase));
    final move = state.scrollTo(y: 250, duration: const .new(seconds: 1));
    expect(state.isScrolling.value, isTrue);
    await tester.pump();
    await tester.pumpWidget(page(axis: .horizontal, y: true));
    await move;
    expect(key.currentState, same(state));
    expect(state.isScrolling.value, isFalse);
    expect(phases, [SchedulerPhase.idle, SchedulerPhase.postFrameCallbacks]);
  });

  testWidgets('明确纵轴但只有横向溢出时，正文按压立即反馈，不抢横拖', (tester) async {
    final card = GlobalKey();
    await tester.pumpWidget(
      host(
        Scroll(
          key: key,
          overflowX: true,
          physics: .clamp,
          scrollbar: const NoScrollbar(),
          children: [
            Div(
              key: card,
              event: .new(onTap: (_) {}),
              child: const SizedBox(width: 500, height: 200),
            ),
          ],
        ),
      ),
    );
    final state = key.currentState!;
    expect(state.maxScrollExtent, 0);
    expect(state.dimensionsOf(.horizontal)!.max, 200);
    final finger = await tester.startGesture(tester.getCenter(find.byKey(card)));
    final input = EventEngin.of(tester.renderObject(find.byKey(card)))!;
    expect(input.pressVisible, isTrue);
    await finger.moveBy(const .new(-70, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(state.offset2D, Offset.zero);
  });

  testWidgets('300×500 的视口按内容形成范围；明确纵拖不消费横向分量', (tester) async {
    await tester.pumpWidget(page(width: double.infinity));
    final state = key.currentState!;
    final body = find.byKey(const ValueKey('body'));
    expect(tester.getSize(body), const Size(300, 1000));
    expect(state.dimensionsOf(.vertical), (viewport: 500.0, min: 0.0, max: 500.0));
    expect(state.dimensionsOf(.horizontal), isNull);
    await tester.pumpWidget(page(x: true));
    expect(key.currentState, same(state));
    expect(tester.getSize(body), const Size(500, 1000));
    expect(state.dimensionsOf(.horizontal), (viewport: 300.0, min: 0.0, max: 200.0));
    await tester.drag(find.byType(Scroll), const .new(-50, -100));
    await tester.pumpAndSettle();
    expect(state.offset2D.dx, 0);
    expect(state.offset2D.dy, isPositive);
    final origin = tester.getTopLeft(body);
    await state.scrollBy(x: 50);
    await tester.pump();
    expect(tester.getTopLeft(body), origin - const Offset(50, 0));
    final notify = state.offset2DListenable;
    await state.scrollTo(x: 1000, y: 1500);
    await tester.pump();
    expect(notify.value, const Offset(200, 500));
    await tester.pumpWidget(page(x: true, width: 330));
    expect(notify.value, const Offset(30, 500));
    await tester.pumpWidget(page());
    expect(notify.value, const Offset(0, 500));
    expect(state.dimensionsOf(.horizontal), isNull);
  });

  testWidgets('横向排列允许纵向溢出；副轴平移同步更新显露和绘制坐标', (tester) async {
    await tester.pumpWidget(page(axis: .horizontal, y: true));
    final state = key.currentState!;
    final body = find.byKey(const ValueKey('body'));
    final origin = tester.getTopLeft(body);
    await tester.drag(find.byType(Scroll), const .new(-100, -50));
    await tester.pumpAndSettle();
    expect(state.offset2D.dx, isPositive);
    expect(state.offset2D.dy, 0);
    await state.scrollTo(x: 40, y: 70);
    await tester.pump();
    expect(state.offset, 40);
    expect(tester.getTopLeft(body), origin - const Offset(40, 70));
    await state.ensureVisible(tester.element(body), alignment: 1);
    await tester.pump();
    expect(state.offset2D, const Offset(200, 500));
  });

  testWidgets('自由拖动同时消费 xy，接管一轴不打断另一轴', (tester) async {
    await tester.pumpWidget(page(axis: null));
    final state = key.currentState!;
    final gesture = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
    await gesture.moveBy(const .new(-40, -60));
    await gesture.moveBy(const .new(-30, -40));
    expect(state.offset2D, const Offset(70, 100));
    await state.scrollTo(x: 10);
    await gesture.moveBy(const .new(-20, -40));
    expect(state.offset2D, const Offset(10, 140));
    await gesture.cancel();
    await tester.pumpAndSettle();
    final activity = state.isScrolling;
    final move = state.scrollTo(x: 100, duration: const .new(milliseconds: 100));
    expect(activity.value, isTrue);
    await tester.pumpAndSettle();
    await move;
    expect(activity.value, isFalse);
    final done = state.scrollTo(x: 150, y: 400, duration: const .new(seconds: 1));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    state.stop(axis: .horizontal);
    final stopped = state.offset2D.dx;
    await tester.pumpAndSettle();
    await done;
    expect(stopped, inExclusiveRange(100, 150));
    expect(state.offset2D, Offset(stopped, 400));
  });

  testWidgets('滚轮和方向键可操作交叉轴，不受正文拖动轴限制', (tester) async {
    await tester.pumpWidget(page(x: true, keyboard: true));
    final state = key.currentState!;
    final point = tester.getCenter(find.byType(Scroll));
    await tester.sendEventToBinding(PointerScrollEvent(position: point, scrollDelta: const .new(80, 0)));
    await tester.pumpAndSettle();
    expect(state.offset2D, const Offset(80, 0));
    final host = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.focusNode != null));
    host.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(state.offset2D, const Offset(130, 0));
  });

  testWidgets('builder 作用于实际窗口；混排横向溢出的普通项不改变网格的有限列宽', (tester) async {
    late ScrollState inside;
    var builds = 0;
    await tester.pumpWidget(
      host(
        Scroll(
          key: key,
          overflowX: true,
          scrollbar: const NoScrollbar(),
          builder: (context, viewport) {
            inside = Scroll.of(context);
            return Padding(padding: const .all(10), child: viewport);
          },
          children: [
            const SizedBox(width: 800, height: 60),
            VirtualGrid.builder(
              crossAxisCount: 4,
              mainAxisExtent: 40,
              itemCount: 10000,
              itemBuilder: (_, i) {
                builds++;
                return SizedBox(key: ValueKey(i));
              },
            ),
          ],
        ),
      ),
    );
    expect(inside, same(key.currentState));
    expect(tester.getSize(find.byType(VirtualViewport)), const Size(280, 480));
    expect(tester.getSize(find.byKey(const ValueKey(0))), const Size(70, 40));
    expect(builds, lessThan(100));
    expect(inside.dimensionsOf(.horizontal)?.max, 520);
    expect(inside.hasList(), isFalse);
    final before = builds;
    await inside.scrollTo(x: 120);
    await tester.pump();
    expect(builds, before);
  });

  testWidgets('虚拟行只测已开窗的宽度；分隔符不占用业务行号', (tester) async {
    var builds = 0;
    await tester.pumpWidget(
      host(
        Scroll(
          key: key,
          overflowX: true,
          scrollbar: const NoScrollbar(),
          children: [
            VirtualList.separated(
              itemCount: 10000,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) {
                builds++;
                return SizedBox(width: 600, height: 40, key: ValueKey(index));
              },
            ),
          ],
        ),
      ),
    );
    final state = key.currentState!;
    expect(state.dimensionsOf(.horizontal)?.max, 300);
    final result = state.jumpToIndex(60);
    await tester.pump();
    expect(await result, isTrue);
    expect(tester.getTopLeft(find.byKey(const ValueKey(60))).dy, tester.getTopLeft(find.byType(Scroll)).dy);
    expect(builds, lessThan(100));
  });
}
