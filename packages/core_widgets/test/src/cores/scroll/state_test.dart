import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show SingleScrollViewport, VirtualViewport;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GlobalKey<ScrollState> key;
  setUp(() => key = GlobalKey<ScrollState>());
  Widget host(Widget body) => Directionality(textDirection: .ltr, child: body);
  Widget page({double height = 1800, double initial = 0}) => host(
    Scroll(
      key: key,
      initialPixels: initial,
      child: SizedBox(height: height),
    ),
  );

  testWidgets('最近 Scope 和 GlobalKey 同一身份，读取不订阅，不存在时给出诊断', (tester) async {
    var builds = 0;
    final inner = GlobalKey<ScrollState>();
    late ScrollState outside, inside;
    await tester.pumpWidget(
      host(
        Scroll(
          key: key,
          child: [
            Builder(
              builder: (context) {
                builds++;
                outside = Scroll.of(context);
                return SizedBox(
                  height: 1200,
                  child: Scroll(
                    key: inner,
                    child: Builder(
                      builder: (context) {
                        builds++;
                        inside = Scroll.of(context);
                        return const SizedBox(height: 2000);
                      },
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
    expect(outside, same(key.currentState));
    expect(inside, same(inner.currentState));
    expect(Scroll.maybeOf(key.currentContext!), isNull);
    expect(() => Scroll.of(key.currentContext!), throwsFlutterError);
    expect(builds, 2);
    outside.jumpBy(100);
    inside.jumpTo(20);
    await tester.pump();
    expect(outside.offset, 100);
    expect(inside.offset, 20);
    expect(builds, 2);
    expect(outside.offsetListenable.value, 100);
  });

  testWidgets('布局修正帧尾去重，尺寸和位置分通道，切换内容保留 State 和监听', (tester) async {
    await tester.pumpWidget(page(initial: 400));
    final state = key.currentState!;
    final offsets = <double>[];
    final ranges = <ScrollDimensions?>[];
    final channel = state.offsetListenable;
    channel.addListener(() => offsets.add(channel.value));
    state.dimensions.addListener(() => ranges.add(state.dimensions.value));
    expect(state.dimensions.value, (min: 0.0, max: 1200.0, viewport: 600.0));
    state.jumpTo(double.nan);
    state.jumpBy(50);
    state.jumpTo(450);
    await tester.pumpWidget(page(initial: 70));
    expect(offsets, [450]);
    expect(ranges, isEmpty);
    await tester.pumpWidget(host(Scroll(key: key, child: const [SizedBox(height: 800)])));
    expect(key.currentState, same(state));
    expect(state.offsetListenable, same(channel));
    expect(offsets, [450, 200]);
    expect(ranges, [(min: 0.0, max: 200.0, viewport: 600.0)]);
    expect(state.extentAfter, 0);
    expect(state.extentBefore, 200);
    expect(state.atEdge, isTrue);
    expect(state.outOfRange, isFalse);
  });

  testWidgets('动画可被命令、换轴、卸载打断，真实起点可以为负', (tester) async {
    await tester.pumpWidget(
      host(
        Scroll(
          key: key,
          center: const ValueKey('center'),
          child: const [
            SizedBox(height: 500),
            SizedBox(key: ValueKey('center'), height: 1800),
          ],
        ),
      ),
    );
    final state = key.currentState!;
    await state.scrollToStart();
    expect(state.offset, -500);
    final future = state.animateBy(1200, duration: const .new(seconds: 2));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    expect(state.motion.value, ScrollMotion.driven);
    await state.scrollToEnd();
    await future;
    expect(state.offset, 1200);
    final previous = state.animateTo(500, duration: const .new(seconds: 2));
    await tester.pumpWidget(host(Scroll(key: key, scrollDirection: .horizontal, child: const SizedBox(width: 1600))));
    await previous;
    expect(state.axis, Axis.horizontal);
    expect(state.motion.value, ScrollMotion.idle);
    expect(state.offset, 800);
    final pending = state.animateTo(40, duration: const .new(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await pending;
    expect(key.currentState, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('拖动衔接惯性只启动和停止各一次', (tester) async {
    await tester.pumpWidget(page());
    final state = key.currentState!;
    final active = <bool>[], phases = <ScrollMotion>[];
    state.isScrolling.addListener(() => active.add(state.isScrolling.value));
    state.motion.addListener(() => phases.add(state.motion.value));
    await tester.fling(find.byType(Scroll), const .new(0, -250), 1000);
    await tester.pumpAndSettle();
    expect(active, [true, false]);
    expect(phases, containsAllInOrder([ScrollMotion.drag, ScrollMotion.fling, ScrollMotion.idle]));
  });

  testWidgets('恢复优先于初值，重新挂载换新 State，禁用恢复时初值按范围夹断', (tester) async {
    final storage = PageStorageBucket();
    Widget mount(bool keep, double initial) => host(
      PageStorage(
        bucket: storage,
        child: KeyedSubtree(
          key: const PageStorageKey('article'),
          child: Scroll(key: key, keepOffset: keep, initialPixels: initial, child: const SizedBox(height: 1600)),
        ),
      ),
    );
    await tester.pumpWidget(mount(true, 40));
    final first = key.currentState!;
    first.jumpTo(280);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(mount(true, 10));
    expect(key.currentState, isNot(same(first)));
    expect(key.currentState!.offset, 280);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(mount(false, 3000));
    expect(key.currentState!.offset, 1000);
    expect(key.currentState!.offsetListenable.value, 1000);
  });

  testWidgets('显露与刷新使用当前绑定，同一请求不重复触发', (tester) async {
    final done = Completer<void>();
    var calls = 0;
    final last = GlobalKey();
    await tester.pumpWidget(
      host(
        Scroll(
          key: key,
          refresher: AndroidRefresher(),
          onRefresh: () {
            calls++;
            return done.future;
          },
          child: [
            const SizedBox(height: 1000),
            SizedBox(key: last, height: 40),
          ],
        ),
      ),
    );
    final state = key.currentState!;
    await state.ensureVisible(last.currentContext!);
    expect(state.offset, 440);
    await state.scrollToStart();
    final request = state.refresh();
    expect(state.refresh(), same(request));
    await tester.pump();
    expect(calls, 1);
    done.complete();
    await tester.pumpAndSettle();
    await request;
    state.closeRefresh();
    await tester.pumpAndSettle();
    await tester.pumpWidget(page());
    await state.refresh();
    expect(calls, 1);
  });

  testWidgets('V1 单正文忽略 spacing；空列表、单成员、虚拟段和混排共享列表视口', (tester) async {
    final child = GlobalKey();
    final item = SizedBox(key: child, height: 840);
    await tester.pumpWidget(host(Scroll(key: key, child: item)));
    final single = tester.renderObject(find.byType(SingleScrollViewport));
    final rect = tester.getRect(find.byKey(child));
    for (final spacing in [100.0, -1.0, double.nan]) {
      await tester.pumpWidget(host(Scroll(key: key, spacing: spacing, child: item)));
      expect(tester.renderObject(find.byType(SingleScrollViewport)), same(single));
      expect(tester.getRect(find.byKey(child)), rect);
      expect(key.currentState!.maxScrollExtent, 240);
    }
    final list = VirtualList.builder(itemCount: 40, itemExtent: 40, itemBuilder: (_, _) => const SizedBox());
    RenderObject? root;
    for (final items in [
      <Widget>[],
      [item],
      [item, list],
      [list],
      <Widget>[],
    ]) {
      await tester.pumpWidget(host(Scroll(key: key, child: items)));
      root ??= tester.renderObject(find.byType(VirtualViewport));
      expect(tester.renderObject(find.byType(VirtualViewport)), same(root));
      expect(find.byType(SingleScrollViewport), findsNothing);
    }
    expect(key.currentState!.maxScrollExtent, 0);
  });

  testWidgets('V9 非法内容报告实际类型，列表间距必须有限且非负', (tester) async {
    for (final invalid in <Object>[
      7,
      <dynamic>[],
      <int>[1],
      const Iterable<Widget>.empty(),
    ]) {
      await tester.pumpWidget(host(Scroll(child: invalid)));
      final error = tester.takeException();
      expect(error, isArgumentError);
      expect(error.toString(), contains(invalid.runtimeType.toString()));
    }
    for (final spacing in [-1.0, double.nan, double.infinity]) {
      await tester.pumpWidget(host(Scroll(spacing: spacing, child: <Widget>[])));
      expect(tester.takeException(), isArgumentError);
    }
  });

  testWidgets('V9 虚拟段作为单正文时在约束边界提示用法', (tester) async {
    final report = FlutterError.onError;
    final errors = <FlutterErrorDetails>[];
    try {
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        host(Scroll(child: VirtualList.builder(itemCount: 50, itemBuilder: (_, _) => const SizedBox(height: 40)))),
      );
      expect(errors.first.exceptionAsString(), contains('child: <Widget>'));
    } finally {
      FlutterError.onError = report;
      await tester.pumpWidget(const SizedBox());
    }
  });
}
