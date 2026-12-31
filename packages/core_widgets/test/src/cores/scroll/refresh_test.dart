import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _RefreshComponents extends Components {
  const _RefreshComponents(this.refresherBuilder);

  @override
  final RefresherBuilder refresherBuilder;
}

class _Refresher extends Refresher {
  const _Refresher({required super.movesContent, this.triggerExtent = 40, this.finishDelay = .zero});

  @override
  final double triggerExtent;

  @override
  final Duration finishDelay;

  @override
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot) {
    return ValueListenableBuilder(
      valueListenable: snapshot,
      builder: (_, value, _) => RepaintBoundary(
        key: ValueKey(value.status?.name ?? 'idle'),
        child: Div(style: .new(bgColor: .new(0xffff0000))),
      ),
    );
  }
}

Widget _page({
  required bool sliver,
  required GlobalKey<ScrollState> scroll,
  required Refresher refresher,
  required Future<void> Function() onRefresh,
  double height = 900,
}) {
  final row = Div(
    key: ValueKey('row'),
    style: .new(height: height),
  );
  return Directionality(
    textDirection: .ltr,
    child: sliver
        ? Scroll(
            key: scroll,
            refresher: refresher,
            onRefresh: onRefresh,
            children: [SizedBox(child: row)],
          )
        : Scroll(key: scroll, refresher: refresher, onRefresh: onRefresh, children: [row]),
  );
}

void main() {
  testWidgets('不启用刷新或显式指定实例时不创建预设，默认构建器读到本层滚动状态', (tester) async {
    final initial = Components.instance;
    addTearDown(() => Components.instance = initial);
    final inner = GlobalKey<ScrollState>();
    final states = <ScrollState?>[];
    final components = _RefreshComponents((context) {
      states.add(Scroll.maybeOf(context));
      return const IosRefresher();
    });
    const refresher = AndroidRefresher();
    var calls = 0;
    Widget page({bool enabled = true, Refresher? explicit}) {
      Components.instance = components;
      return Directionality(
        textDirection: .ltr,
        child: App(
          child: Scroll(
            children: [
              SizedBox(
                height: 200,
                child: Scroll(
                  key: inner,
                  refresher: explicit,
                  onRefresh: enabled ? () async => calls++ : null,
                  children: [const SizedBox(height: 400)],
                ),
              ),
            ],
          ),
        ),
      );
    }

    await tester.pumpWidget(page(enabled: false));
    final state = inner.currentState!;
    await state.showRefresh();
    state.closeRefresh();
    await tester.pumpWidget(page(explicit: refresher));
    expect(states, isEmpty);
    final request = state.showRefresh();
    await tester.pumpAndSettle();
    await request;
    expect(calls, 1);
    await tester.pumpWidget(page(enabled: false, explicit: refresher));
    await state.showRefresh();
    expect(calls, 1);
    expect(states, isEmpty);
    await tester.pumpWidget(page());
    expect(states, [inner.currentState]);
  });

  testWidgets('同步重入复用任务，提前关闭不取消请求，迟到的结果不收起新指示器', (tester) async {
    final key = GlobalKey<ScrollState>();
    final first = Completer<void>(), second = Completer<void>();
    var calls = 0;
    late Future<void> reentered;
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          key: key,
          refresher: const _Refresher(movesContent: false),
          onRefresh: () {
            reentered = key.currentState!.showRefresh();
            return ++calls == 1 ? first.future : second.future;
          },
          children: const <Widget>[],
        ),
      ),
    );
    final state = key.currentState!;
    final request = state.showRefresh();
    expect(reentered, same(request));
    await tester.pumpAndSettle();
    state.closeRefresh();
    state.closeRefresh();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idle')), findsOneWidget);
    final next = state.showRefresh();
    expect(next, isNot(same(request)));
    expect(reentered, same(next));
    expect(calls, 2);
    final error = StateError('第一次请求失败');
    final failed = expectLater(request, throwsA(same(error)));
    first.completeError(error);
    await failed;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('refresh')), findsOneWidget);
    expect(state.showRefresh(), same(next));
    second.complete();
    await tester.pumpAndSettle();
    await next;
    expect(find.byKey(const ValueKey('idle')), findsOneWidget);
  });

  testWidgets('两列表共享同一配置，手势、主动请求、间隙与关闭互不影响', (tester) async {
    const config = _Refresher(movesContent: true);
    final keys = [GlobalKey<ScrollState>(), GlobalKey<ScrollState>()];
    final tasks = [Completer<void>(), Completer<void>()];
    final calls = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            for (final (index, key) in keys.indexed)
              Expanded(
                child: Scroll(
                  key: key,
                  refresher: config,
                  onRefresh: () {
                    calls.add(index);
                    return tasks[index].future;
                  },
                  children: [SizedBox(key: ValueKey('row-$index'), height: 600)],
                ),
              ),
          ],
        ),
      ),
    );
    final first = keys.first.currentState!, second = keys.last.currentState!;
    double top(int index) => tester.getTopLeft(find.byKey(ValueKey('row-$index'))).dy;
    final finger = await tester.startGesture(const .new(150, 60));
    await finger.moveBy(const .new(0, 30));
    await finger.moveBy(const .new(0, 140));
    await tester.pump();
    expect(top(0), greaterThan(config.triggerExtent));
    expect(top(1), 300);
    expect(calls, isEmpty);
    await finger.up();
    final a = first.showRefresh();
    final b = second.showRefresh();
    expect(b, isNot(same(a)));
    expect(first.showRefresh(), same(a));
    expect(second.showRefresh(), same(b));
    await tester.pumpAndSettle();
    expect(calls, [0, 1]);
    expect(top(0), 40);
    expect(top(1), 340);
    first.closeRefresh();
    await tester.pumpAndSettle();
    expect(top(0), 0);
    expect(top(1), 340);
    tasks.first.complete();
    await a;
    expect(second.showRefresh(), same(b));
    tasks.last.complete();
    await tester.pumpAndSettle();
    await b;
    expect(top(1), 300);
    expect(calls, [0, 1]);
  });

  testWidgets('撤下视口或阈值无效时主动刷新安全返回，挂回后按新回调发起', (tester) async {
    final key = GlobalKey<ScrollState>();
    var calls = 0;
    Widget page({double threshold = 40, bool visible = true}) => Directionality(
      textDirection: .ltr,
      child: Scroll(
        key: key,
        refresher: _Refresher(movesContent: false, triggerExtent: threshold),
        onRefresh: () async => calls++,
        builder: (_, viewport) => visible ? viewport : const SizedBox.shrink(),
        children: const [SizedBox(height: 800)],
      ),
    );
    await tester.pumpWidget(page(visible: false));
    final state = key.currentState!;
    await state.showRefresh();
    for (final value in [0.0, -1.0, double.nan, double.infinity]) {
      await tester.pumpWidget(page(threshold: value));
      await state.showRefresh();
    }
    expect(calls, 0);
    await tester.pumpWidget(page());
    final request = state.showRefresh();
    await tester.pumpAndSettle();
    await request;
    expect(calls, 1);
  });

  testWidgets('禁用再启用和卸载时旧任务仍独立结算，不改写新窗口', (tester) async {
    final key = GlobalKey<ScrollState>();
    final first = Completer<void>(), second = Completer<void>();
    final calls = <int>[];
    Widget page(int? version) => Directionality(
      textDirection: .ltr,
      child: Scroll(
        key: key,
        refresher: const _Refresher(movesContent: true),
        onRefresh: version == null
            ? null
            : () {
                calls.add(version);
                return version == 1 ? first.future : second.future;
              },
        children: const [SizedBox(height: 900)],
      ),
    );
    await tester.pumpWidget(page(1));
    final state = key.currentState!;
    final old = state.showRefresh();
    await tester.pump();
    await tester.pumpWidget(page(2));
    expect(state.showRefresh(), same(old));
    await tester.pumpAndSettle();
    expect(state.maxScrollExtent, 340);
    await tester.pumpWidget(page(null));
    await state.showRefresh();
    expect(state.maxScrollExtent, 300);
    expect(calls, [1]);
    await tester.pumpWidget(page(3));
    final current = state.showRefresh();
    expect(calls, [1, 3]);
    first.complete();
    await old;
    await tester.pumpAndSettle();
    expect(state.showRefresh(), same(current));
    expect(state.maxScrollExtent, 340);
    await tester.pumpWidget(const SizedBox.shrink());
    final error = StateError('已卸载的请求');
    final failed = expectLater(current, throwsA(same(error)));
    second.completeError(error);
    await failed;
    await state.showRefresh();
    state.closeRefresh();
    await tester.pump();
    expect(calls, [1, 3]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GlobalKey 移接不释放在途请求，挂回后仍能通过手势刷新', (tester) async {
    final key = GlobalKey<ScrollState>();
    final task = Completer<void>();
    var calls = 0;
    Widget page(bool wrap) {
      final scroll = Scroll(
        key: key,
        refresher: const _Refresher(movesContent: true),
        onRefresh: () {
          calls++;
          return task.future;
        },
        children: const [SizedBox(height: 900)],
      );
      return Directionality(
        textDirection: .ltr,
        child: wrap ? RepaintBoundary(child: scroll) : scroll,
      );
    }

    await tester.pumpWidget(page(false));
    final state = key.currentState!;
    final request = state.showRefresh();
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(true));
    expect(key.currentState, same(state));
    expect(state.showRefresh(), same(request));
    expect(state.maxScrollExtent, 340);
    expect(calls, 1);
    task.complete();
    await tester.pumpAndSettle();
    await request;
    expect(state.maxScrollExtent, 300);
    await tester.pumpWidget(page(false));
    await tester.drag(find.byType(Scroll), const .new(0, 160));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(state.maxScrollExtent, 300);
  });

  for (final remove in [false, true]) {
    testWidgets('越过阈值后移接指示器不丢松手，撤下正文则取消拉动，remove=$remove', (tester) async {
      final key = GlobalKey<ScrollState>();
      final task = Completer<void>();
      final changed = ValueNotifier(false);
      addTearDown(changed.dispose);
      var calls = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Scroll.single(
            key: key,
            refresher: const _Refresher(movesContent: true),
            onRefresh: () {
              calls++;
              return task.future;
            },
            builder: (_, view) => ValueListenableBuilder(
              valueListenable: changed,
              builder: (_, wrap, _) => !wrap
                  ? view
                  : remove
                  ? const SizedBox.shrink()
                  : RepaintBoundary(child: view),
            ),
            child: const SizedBox(height: 900),
          ),
        ),
      );
      final state = key.currentState!;
      final finger = await tester.startGesture(const .new(200, 100));
      await finger.moveBy(const .new(0, 30));
      await finger.moveBy(const .new(0, 140));
      await tester.pump();
      expect(find.byKey(const ValueKey('armed')), findsOneWidget);
      changed.value = true;
      await tester.pump();
      await finger.up();
      expect(calls, remove ? 0 : 1);
      changed.value = false;
      await tester.pump();
      if (remove) expect(state.maxScrollExtent, 300);
      final pending = state.showRefresh();
      expect(calls, 1);
      task.complete();
      await tester.pumpAndSettle();
      await pending;
      expect(state.maxScrollExtent, 300);
    });
  }

  testWidgets('停靠动画尚未完成时换成让位式预设，首帧使用新间隙，不打断原请求结算', (tester) async {
    final key = GlobalKey<ScrollState>();
    final task = Completer<void>();
    Widget page(Refresher skin) => _page(sliver: false, scroll: key, refresher: skin, onRefresh: () => task.future);
    await tester.pumpWidget(page(const AndroidRefresher()));
    final state = key.currentState!;
    final request = state.showRefresh();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 80));
    const ios = IosRefresher();
    await tester.pumpWidget(page(ios));
    expect(state.showRefresh(), same(request));
    expect(state.maxScrollExtent, 300 + ios.refreshingExtent);
    task.complete();
    await tester.pumpAndSettle();
    await request;
    expect(state.maxScrollExtent, 300);
  });

  testWidgets('完成停留与收起不延长业务 Future，换回调只影响下一次请求', (tester) async {
    final key = GlobalKey<ScrollState>();
    final calls = <int>[];
    Widget page(int version) => Directionality(
      textDirection: .ltr,
      child: Scroll(
        key: key,
        refresher: const _Refresher(movesContent: false, finishDelay: .new(seconds: 2)),
        onRefresh: () async => calls.add(version),
        children: const [SizedBox(height: 900)],
      ),
    );
    await tester.pumpWidget(page(1));
    final state = key.currentState!;
    final request = state.showRefresh();
    await tester.pumpWidget(page(2));
    expect(state.showRefresh(), same(request));
    await tester.pump(const .new(milliseconds: 300));
    await tester.pump();
    await request;
    expect(calls, [1]);
    expect(find.byKey(const ValueKey('done')), findsOneWidget);
    state.closeRefresh();
    await tester.pumpAndSettle();
    final next = state.showRefresh();
    await tester.pump();
    await tester.pump(const .new(seconds: 1));
    await next;
    expect(calls, [1, 2]);
    await tester.pump(const .new(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idle')), findsOneWidget);
  });

  for (final platform in TargetPlatform.values) {
    testWidgets('仅传 onRefresh 时按平台刷新，切换预设和外观不重启任务', (tester) async {
      final task = Completer<void>();
      var calls = 0;
      const row = ValueKey('content');
      Widget page([Refresher? refresher]) => Directionality(
        textDirection: .ltr,
        child: Scroll(
          refresher: refresher,
          onRefresh: () {
            calls++;
            return task.future;
          },
          children: const [SizedBox(key: row, height: 900)],
        ),
      );

      await tester.pumpWidget(page());
      final gesture = await tester.startGesture(const .new(200, 100));
      await gesture.moveBy(const .new(0, 30));
      await gesture.moveBy(const .new(0, 180));
      await gesture.up();
      await tester.pump();
      expect(calls, 1);
      await tester.pump(const .new(seconds: 1));
      final gap = switch (platform) {
        .android || .fuchsia => 0.0,
        .iOS || .macOS || .linux || .windows => const IosRefresher().refreshingExtent,
      };
      expect(tester.getTopLeft(find.byKey(row)).dy, closeTo(gap, .01));

      final state = tester.state<ScrollState>(find.byType(Scroll));
      final builder = Components.instance.refresherBuilder;
      final preset = builder(state.context);
      expect(builder(state.context), same(preset));
      final request = state.showRefresh();
      await tester.pumpWidget(page(const _Refresher(movesContent: false)));
      expect(find.byKey(const ValueKey('refresh')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(row)).dy, 0);
      expect(state.showRefresh(), same(request));
      await tester.pumpWidget(page(preset));
      expect(tester.getTopLeft(find.byKey(row)).dy, closeTo(gap, .01));
      expect(state.showRefresh(), same(request));
      expect(calls, 1);
      task.complete();
      await tester.pumpAndSettle();
      await request;
      expect(tester.getTopLeft(find.byKey(row)).dy, 0);
    }, variant: TargetPlatformVariant.only(platform));
  }

  for (final sliver in [false, true]) {
    for (final movesContent in [false, true]) {
      testWidgets('刷新停靠与回位 sliver=$sliver movesContent=$movesContent', (tester) async {
        final scroll = GlobalKey<ScrollState>();
        final refresh = _Refresher(movesContent: movesContent);
        final task = Completer<void>();
        var calls = 0;
        await tester.pumpWidget(
          _page(
            sliver: sliver,
            scroll: scroll,
            refresher: refresh,
            onRefresh: () {
              calls++;
              return task.future;
            },
          ),
        );
        if (!sliver) expect(tester.allRenderObjects.whereType<RenderSliver>(), isEmpty);
        final row = find.byKey(ValueKey('row'));
        final state = scroll.currentState!;
        final request = state.showRefresh();
        expect(state.showRefresh(), same(request));
        await tester.pumpAndSettle();
        expect(calls, 1);
        final gap = movesContent ? 40.0 : 0.0;
        expect(tester.getTopLeft(row).dy, closeTo(gap, .01));
        expect(scroll.currentState!.maxScrollExtent, closeTo(300 + gap, .01));
        final indicator = find.byKey(ValueKey('refresh'));
        expect(indicator, findsOneWidget);
        if (!sliver) {
          // 核对实际绘制层序，不能仅凭正文是否移动判断指示器在上方还是下方。
          final contentLayer = tester.layerListOf(row).first;
          final indicatorLayer = tester.layerListOf(indicator).first;
          expect(
            tester.layers,
            containsAllInOrder(movesContent ? [indicatorLayer, contentLayer] : [contentLayer, indicatorLayer]),
          );
        }
        scroll.currentState!.jumpTo(120 + gap);
        await tester.pump();
        expect(tester.getTopLeft(row).dy, -120);
        task.complete();
        await tester.pumpAndSettle();
        await request;
        expect(tester.getTopLeft(row).dy, closeTo(-120, .01));
        expect(scroll.currentState!.maxScrollExtent, 300);
        expect(scroll.currentState!.offset, closeTo(120, .01));
        await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
        await state.showRefresh();
        state.closeRefresh();
        expect(calls, 1);
      });
    }

    testWidgets('短内容可下拉刷新，松手后触发一次 sliver=$sliver', (tester) async {
      final scroll = GlobalKey<ScrollState>();
      var calls = 0;
      await tester.pumpWidget(
        _page(
          sliver: sliver,
          scroll: scroll,
          refresher: const _Refresher(movesContent: true),
          onRefresh: () async {
            calls++;
          },
          height: 60,
        ),
      );
      final gesture = await tester.startGesture(.new(200, 120));
      await gesture.moveBy(.new(0, 30));
      await gesture.moveBy(.new(0, 160));
      await tester.pump();
      expect(find.byKey(ValueKey('armed')), findsOneWidget);
      expect(calls, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(tester.getTopLeft(find.byKey(ValueKey('row'))).dy, closeTo(0, .01));
      expect(scroll.currentState!.offset, 0);
    });
  }
}
