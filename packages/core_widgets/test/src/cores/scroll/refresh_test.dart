import 'dart:async';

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
  _Refresher({required super.movesContent});

  @override
  double get triggerExtent => 40;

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
  required ScrollDriver scroll,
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
        ? Scroll.virtual(
            controller: scroll,
            refresher: refresher,
            onRefresh: onRefresh,
            segments: [SizedBox(child: row)],
          )
        : Scroll(controller: scroll, refresher: refresher, onRefresh: onRefresh, children: [row]),
  );
}

void main() {
  testWidgets('不启用刷新或显式指定实例时不创建预设，默认构建器读到本层位置', (tester) async {
    final inner = ScrollDriver();
    addTearDown(inner.dispose);
    final positions = <ScrollHostPosition?>[];
    final components = _RefreshComponents((context) {
      positions.add(ScrollScope.maybeOf(context));
      return IosRefresher();
    });
    final refresher = AndroidRefresher();
    var calls = 0;
    Widget page({bool enabled = true, Refresher? explicit}) => Directionality(
      textDirection: .ltr,
      child: ComponentProvider(
        components: components,
        child: Scroll(
          children: [
            SizedBox(
              height: 200,
              child: Scroll.single(
                controller: inner,
                refresher: explicit,
                onRefresh: enabled ? () async => calls++ : null,
                child: const SizedBox(height: 400),
              ),
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(page(enabled: false));
    await tester.pumpWidget(page(explicit: refresher));
    expect(positions, isEmpty);
    final request = refresher.show();
    await tester.pumpAndSettle();
    await request;
    expect(calls, 1);
    await tester.pumpWidget(page(enabled: false, explicit: refresher));
    await refresher.show();
    expect(calls, 1);
    expect(positions, isEmpty);
    await tester.pumpWidget(page());
    expect(positions, [inner.position]);
  });

  testWidgets('同步重入复用任务，提前关闭不取消请求，迟到的结果不收起新指示器', (tester) async {
    final refresher = _Refresher(movesContent: false);
    final first = Completer<void>(), second = Completer<void>();
    var calls = 0;
    late Future<void> reentered;
    await refresher.show();
    refresher.close();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          refresher: refresher,
          onRefresh: () {
            reentered = refresher.show();
            return ++calls == 1 ? first.future : second.future;
          },
          children: const [],
        ),
      ),
    );
    final request = refresher.show();
    expect(reentered, same(request));
    await tester.pumpAndSettle();
    refresher.close();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idle')), findsOneWidget);
    final next = refresher.show();
    expect(next, isNot(same(request)));
    expect(calls, 2);
    final error = StateError('第一次请求失败');
    final failed = expectLater(request, throwsA(same(error)));
    first.completeError(error);
    await failed;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('refresh')), findsOneWidget);
    expect(refresher.show(), same(next));
    second.complete();
    await tester.pumpAndSettle();
    await next;
    expect(find.byKey(const ValueKey('idle')), findsOneWidget);
  });

  testWidgets('同一实例不能接管第二个列表，第一份绑定仍可用', (tester) async {
    final first = AndroidRefresher(), second = IosRefresher();
    final calls = <int>[];
    Widget page(Refresher other) => Directionality(
      textDirection: .ltr,
      child: Column(
        children: [
          for (final (index, refresher) in [first, other].indexed)
            Expanded(
              child: Scroll(refresher: refresher, onRefresh: () async => calls.add(index), children: const []),
            ),
        ],
      ),
    );
    await tester.pumpWidget(page(second));
    await tester.pumpWidget(page(first));
    expect(tester.takeException(), isA<StateError>());
    await tester.pumpWidget(page(second));
    final request = first.show();
    await tester.pumpAndSettle();
    await request;
    expect(calls, [0]);
  });

  for (final platform in TargetPlatform.values) {
    testWidgets('仅传 onRefresh 时按平台刷新，换绑预设刷新器不重启任务', (tester) async {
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
        .iOS || .macOS || .linux || .windows => IosRefresher().refreshingExtent,
      };
      expect(tester.getTopLeft(find.byKey(row)).dy, closeTo(gap, .01));

      final context = tester.element(find.byType(Scroll));
      final builder = ComponentProvider.of(context).refresherBuilder;
      final first = builder(context);
      final next = builder(context);
      expect(next, isNot(same(first)));
      await tester.pumpWidget(page(first));
      final request = first.show();
      await tester.pumpWidget(page(next));
      first.close();
      await first.show();
      expect(next.show(), same(request));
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
        final scroll = ScrollDriver();
        addTearDown(scroll.dispose);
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
        final request = refresh.show();
        expect(refresh.show(), same(request));
        await tester.pumpAndSettle();
        expect(calls, 1);
        final gap = movesContent ? 40.0 : 0.0;
        expect(tester.getTopLeft(row).dy, closeTo(gap, .01));
        expect(scroll.position.maxScrollExtent, closeTo(300 + gap, .01));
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
        scroll.jumpTo(120 + gap);
        await tester.pump();
        expect(tester.getTopLeft(row).dy, -120);
        task.complete();
        await tester.pumpAndSettle();
        await request;
        expect(tester.getTopLeft(row).dy, closeTo(-120, .01));
        expect(scroll.position.maxScrollExtent, 300);
        expect(scroll.offset, closeTo(120, .01));
        await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
        await refresh.show();
        expect(calls, 1);
      });
    }

    testWidgets('短内容可下拉刷新，松手后触发一次 sliver=$sliver', (tester) async {
      final scroll = ScrollDriver();
      addTearDown(scroll.dispose);
      var calls = 0;
      await tester.pumpWidget(
        _page(
          sliver: sliver,
          scroll: scroll,
          refresher: _Refresher(movesContent: true),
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
      expect(scroll.offset, 0);
    });
  }
}
