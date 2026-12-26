import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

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
        child: Div(style: Style(bgColor: Color(0xffff0000))),
      ),
    );
  }
}

Widget _page({
  required bool sliver,
  required ScrollController scroll,
  required RefreshController refresh,
  required Future<void> Function() onRefresh,
  bool movesContent = true,
  double height = 900,
}) {
  final row = Div(
    key: ValueKey('row'),
    style: Style(height: height),
  );
  final refresher = _Refresher(movesContent: movesContent);
  return Directionality(
    textDirection: .ltr,
    child: sliver
        ? Scroll.sliver(
            controller: scroll,
            refreshController: refresh,
            refresher: refresher,
            onRefresh: onRefresh,
            slivers: [SliverToBoxAdapter(child: row)],
          )
        : Scroll(
            controller: scroll,
            refreshController: refresh,
            refresher: refresher,
            onRefresh: onRefresh,
            children: [row],
          ),
  );
}

void main() {
  for (final platform in TargetPlatform.values) {
    testWidgets('不注入 Provider 时仅传 onRefresh 即可按平台刷新，换绑控制器不重启任务', (tester) async {
      final first = RefreshController();
      final next = RefreshController();
      final task = Completer<void>();
      var calls = 0;
      const row = ValueKey('content');
      Widget page(RefreshController controller) => Directionality(
        textDirection: .ltr,
        child: Scroll(
          refreshController: controller,
          onRefresh: () {
            calls++;
            return task.future;
          },
          children: const [SizedBox(key: row, height: 900)],
        ),
      );

      await tester.pumpWidget(page(first));
      final request = first.show();
      await tester.pump();
      await tester.pumpWidget(page(next));
      await first.show();
      expect(next.show(), same(request));
      expect(calls, 1);
      await tester.pump(const Duration(seconds: 1));
      final gap = switch (platform) {
        .android || .fuchsia => 0.0,
        .iOS || .macOS || .linux || .windows => const IosRefresher().refreshingExtent,
      };
      expect(tester.getTopLeft(find.byKey(row)).dy, closeTo(gap, .01));
      task.complete();
      await tester.pumpAndSettle();
      await request;
      expect(tester.getTopLeft(find.byKey(row)).dy, 0);
    }, variant: TargetPlatformVariant.only(platform));
  }

  for (final sliver in [false, true]) {
    for (final movesContent in [false, true]) {
      testWidgets('刷新停靠与回位 sliver=$sliver movesContent=$movesContent', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final refresh = RefreshController();
        final task = Completer<void>();
        var calls = 0;
        await tester.pumpWidget(
          _page(
            sliver: sliver,
            scroll: scroll,
            refresh: refresh,
            movesContent: movesContent,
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
        await tester.pumpWidget(Div(style: Style(width: 0, height: 0)));
        await refresh.show();
        expect(calls, 1);
      });
    }

    testWidgets('短内容可下拉刷新，松手后触发一次 sliver=$sliver', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final refresh = RefreshController();
      var calls = 0;
      await tester.pumpWidget(
        _page(
          sliver: sliver,
          scroll: scroll,
          refresh: refresh,
          onRefresh: () async {
            calls++;
          },
          height: 60,
        ),
      );
      final gesture = await tester.startGesture(Offset(200, 120));
      await gesture.moveBy(Offset(0, 30));
      await gesture.moveBy(Offset(0, 160));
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
