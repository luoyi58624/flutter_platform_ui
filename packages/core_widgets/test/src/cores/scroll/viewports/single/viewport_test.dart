import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/src/cores/scroll/viewport.dart' show SingleViewport, VirtualViewport;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

/// 统计正文真实的布局次数，不用 Widget 的重建次数代替。
class _Probe extends LeafRenderObjectWidget {
  const _Probe();

  @override
  _RenderProbe createRenderObject(BuildContext context) => _RenderProbe();
}

class _RenderProbe extends RenderBox {
  int layouts = 0;

  @override
  void performLayout() {
    layouts++;
    size = constraints.constrain(const .new(600, 1000));
  }
}

void main() {
  _Binding();
  const key = ValueKey('body');
  final body = find.byKey(key);
  final viewport = find.byType(SingleViewport);
  ScrollState state(WidgetTester tester) => tester.state<ScrollState>(find.byType(Scroll));
  Offset origin(WidgetTester tester) => tester.getTopLeft(body) - tester.getTopLeft(viewport);

  Widget host(Widget child, {TextDirection direction = .ltr, bool tight = true}) => EventEngin.root(
    child: Directionality(
      textDirection: direction,
      child: Center(child: tight ? SizedBox(width: 300, height: 500, child: child) : child),
    ),
  );

  testWidgets('三个构造都直接提供本层的视口构建器', (tester) async {
    const mixed = Scroll(children: [SizedBox(height: 800)]);
    const single = Scroll.single(child: SizedBox(height: 900));
    await tester.pumpWidget(host(mixed));
    final scroll = state(tester);
    expect(mixed.viewportBuilder(scroll.context, scroll), isA<VirtualViewport>());
    expect(scroll.maxScrollExtent, 300);
    await tester.pumpWidget(host(single));
    expect(state(tester), same(scroll));
    expect(single.viewportBuilder(scroll.context, scroll), isA<SingleViewport>());
    expect(scroll.maxScrollExtent, 400);
    await tester.pumpWidget(
      host(
        Scroll(children: [VirtualList.builder(itemCount: 50, itemExtent: 40, itemBuilder: (_, _) => const SizedBox())]),
      ),
    );
    expect(scroll.hasList(), isTrue);
    var builds = 0;
    Widget custom(BuildContext context, ScrollState owner) {
      builds++;
      expect(Scroll.of(context), same(owner));
      expect(owner, same(scroll));
      expect(owner.hasList(), isFalse);
      return const SizedBox.expand();
    }

    final view = Scroll.viewport(viewportBuilder: custom);
    await tester.pumpWidget(host(view));
    expect(view.viewportBuilder, same(custom));
    expect(builds, 1);
    expect(scroll.hasDimensions, isFalse);
  });

  testWidgets('单盒正文直接挂在视口下，双轴内边距随正文滚动，平移不重新布局', (tester) async {
    await tester.pumpWidget(host(const Scroll.single(overflowX: true, padding: .all(10), child: _Probe())));
    final scroll = state(tester);
    final probe = tester.renderObject<_RenderProbe>(find.byType(_Probe));
    expect(find.byType(VirtualViewport), findsNothing);
    expect(probe.parent, same(tester.renderObject(viewport)));
    expect(scroll.dimensionsOf(.horizontal), (viewport: 300.0, min: 0.0, max: 320.0));
    expect(scroll.dimensionsOf(.vertical), (viewport: 500.0, min: 0.0, max: 520.0));
    final start = probe.localToGlobal(.zero);
    final layouts = probe.layouts;
    expect(start - tester.getTopLeft(viewport), const Offset(10, 10));
    await scroll.scrollTo(x: 70, y: 140);
    await tester.pump();
    expect(probe.localToGlobal(.zero) - start, const Offset(-70, -140));
    expect(probe.layouts, layouts);
    expect(scroll.hasList(), isFalse);
    expect(await scroll.jumpToIndex(1), isFalse);
  });

  for (final axis in Axis.values) {
    testWidgets('单盒松约束自然收缩，干布局和固有尺寸不改写范围：${axis.name}', (tester) async {
      await tester.pumpWidget(
        host(
          Scroll.single(
            scrollAxis: axis,
            padding: const .fromLTRB(3, 5, 7, 9),
            child: const SizedBox(key: key, width: 80, height: 40),
          ),
          tight: false,
        ),
      );
      final scroll = state(tester);
      final box = tester.renderObject<RenderBox>(viewport);
      expect(box.size, const Size(90, 54));
      expect(origin(tester), const Offset(3, 5));
      expect(box.getDryLayout(const .new()), box.size);
      expect(box.getDryLayout(const .tightFor(width: 30, height: 20)), const Size(30, 20));
      expect(box.getMinIntrinsicWidth(100), 90);
      expect(box.getMaxIntrinsicWidth(100), 90);
      expect(box.getMinIntrinsicHeight(200), 54);
      expect(box.getMaxIntrinsicHeight(200), 54);
      expect(scroll.viewportDimension, axis == .vertical ? 54 : 90);
      expect(scroll.maxScrollExtent, 0);
    });

    testWidgets('单盒紧交叉约束扣除留白后撑满，不放开未启用的轴：${axis.name}', (tester) async {
      await tester.pumpWidget(
        host(
          Scroll.single(
            scrollAxis: axis,
            padding: const .all(10),
            child: const SizedBox(key: key, width: 60, height: 40),
          ),
        ),
      );
      expect(tester.getSize(body), axis == .vertical ? const Size(280, 40) : const Size(60, 480));
      expect(state(tester).dimensionsOf(axis == .vertical ? .horizontal : .vertical), isNull);
    });
  }

  testWidgets('横排反向从正文右端起滚，纵向溢出独立移动', (tester) async {
    await tester.pumpWidget(
      host(
        const Scroll.single(
          scrollAxis: .horizontal,
          reverse: true,
          overflowY: true,
          child: SizedBox(key: key, width: 900, height: 800),
        ),
      ),
    );
    final scroll = state(tester);
    expect(origin(tester), const Offset(-600, 0));
    scroll.jumpTo(50);
    await tester.pump();
    expect(origin(tester), const Offset(-550, 0));
    await scroll.scrollTo(y: 60);
    await tester.pump();
    expect(origin(tester), const Offset(-550, -60));
  });

  testWidgets('横排 RTL 主轴无界时按内容收缩，有限时从右边留白起滚', (tester) async {
    const view = Scroll.single(
      scrollAxis: .horizontal,
      padding: .directional(start: 12, end: 8),
      child: SizedBox(key: key, width: 400, height: 60),
    );
    await tester.pumpWidget(host(const Row(children: [view]), direction: .rtl, tight: false));
    expect(tester.getSize(viewport), const Size(420, 60));
    expect(state(tester).maxScrollExtent, 0);
    await tester.pumpWidget(host(view, direction: .rtl));
    expect(origin(tester).dx, -112);
    await state(tester).scrollToEnd();
    await tester.pump();
    expect(origin(tester).dx, 8);
  });

  testWidgets('RTL 纵向反转时两轴都从末边留白开始，滚到底露出另一端', (tester) async {
    await tester.pumpWidget(
      host(
        const Scroll.single(
          reverse: true,
          overflowX: true,
          padding: .directional(start: 12, end: 8, top: 6, bottom: 14),
          child: SizedBox(key: key, width: 600, height: 1000),
        ),
        direction: .rtl,
      ),
    );
    expect(origin(tester), const Offset(-312, -514));
    await state(tester).scrollTo(x: 320, y: 520);
    await tester.pump();
    expect(origin(tester), const Offset(8, 6));
  });

  for (final free in [false, true]) {
    testWidgets('单盒正文斜拖按配置决定是否接收副轴 free=$free', (tester) async {
      await tester.pumpWidget(
        host(
          Scroll.single(
            scrollAxis: free ? null : .vertical,
            overflowX: true,
            dragStartBehavior: .down,
            physics: .clamp,
            child: const SizedBox(key: key, width: 600, height: 1000),
          ),
        ),
      );
      final scroll = state(tester);
      if (!free) await scroll.scrollTo(x: 40, y: 90);
      final finger = await tester.startGesture(tester.getCenter(viewport));
      await finger.moveBy(const .new(-40, -80));
      await tester.pump();
      expect(scroll.offset2D, free ? const Offset(40, 80) : const Offset(40, 170));
      expect(origin(tester), -scroll.offset2D);
      await finger.cancel();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('单盒换正文首帧夹断两个方向，空盒不保留旧范围', (tester) async {
    Widget page(Widget child) => host(Scroll.single(overflowX: true, child: child));
    await tester.pumpWidget(page(const SizedBox(width: 800, height: 1800)));
    final scroll = state(tester);
    final box = tester.renderObject(viewport);
    await scroll.scrollTo(x: 420, y: 1100);
    await tester.pumpWidget(page(const SizedBox(key: key, width: 350, height: 650)));
    expect(state(tester), same(scroll));
    expect(tester.renderObject(viewport), same(box));
    expect(scroll.offset2D, const Offset(50, 150));
    expect(origin(tester), const Offset(-50, -150));
    await tester.pumpWidget(page(const SizedBox.shrink()));
    expect(scroll.offset2D, Offset.zero);
    expect(scroll.dimensionsOf(.horizontal)!.max, 0);
    expect(scroll.dimensionsOf(.vertical)!.max, 0);
  });

  testWidgets('单盒双轴最短显露后实际点击原先在窗口外的目标', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Scroll.single(
          overflowX: true,
          scrollbar: const NoScrollbar(),
          child: Padding(
            padding: const .fromLTRB(440, 740, 140, 240),
            child: Div(
              key: key,
              event: .new(onTap: (_) => taps++),
              style: const .new(width: 20, height: 20, bgColor: .new(0xff000000)),
            ),
          ),
        ),
      ),
    );
    final scroll = state(tester);
    expect(body.hitTestable(), findsNothing);
    await scroll.ensureVisible(tester.element(body));
    await tester.pump();
    expect(scroll.offset2D, const Offset(160, 260));
    expect(origin(tester), const Offset(280, 480));
    expect(body.hitTestable(), findsOneWidget);
    await tester.tap(body);
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  for (final moves in [false, true]) {
    testWidgets('单盒刷新真实挂载，只有让位模式改变正文坐标和范围 moves=$moves', (tester) async {
      final refresh = moves ? const IosRefresher() : const AndroidRefresher();
      final task = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(
        host(
          Scroll.single(
            padding: const .all(10),
            onRefresh: () {
              calls++;
              return task.future;
            },
            refresher: refresh,
            child: const SizedBox(key: key, height: 800),
          ),
        ),
      );
      final scroll = state(tester);
      final pending = scroll.showRefresh();
      await tester.pump();
      await tester.pump(const .new(seconds: 1));
      final gap = moves ? refresh.refreshingExtent : 0.0;
      expect(calls, 1);
      expect(origin(tester).dy, closeTo(10 + gap, .01));
      expect(scroll.maxScrollExtent, closeTo(320 + gap, .01));
      task.complete();
      await tester.pumpAndSettle();
      await pending;
      expect(origin(tester).dy, 10);
      expect(scroll.maxScrollExtent, 320);
    });
  }

  testWidgets('单盒拒绝依赖虚拟窗口的懒段，提示正确入口且不提前建行', (tester) async {
    final report = FlutterError.onError;
    final errors = <FlutterErrorDetails>[];
    var builds = 0;
    try {
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        host(
          Scroll.single(
            child: VirtualList.builder(
              itemCount: 10000,
              itemBuilder: (_, _) {
                builds++;
                return const SizedBox(height: 40);
              },
            ),
          ),
        ),
      );
      expect(errors.first.exceptionAsString(), contains('Scroll(children:'));
      expect(builds, 0);
    } finally {
      FlutterError.onError = report;
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
