import 'dart:async';

import 'package:core_widgets/cores.dart' show Div, IosScrollbar, IosRefresher, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widgets.dart' show CustomScrollView;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Widget app(Widget child, {CupertinoVersion version = .ios26}) => CupertinoApp(
    version: version,
    home: CupertinoPageScaffold(child: child),
  );

  for (final version in CupertinoVersion.values) {
    testWidgets('$version 大标题随 Scroll 折叠，刷新期间保留原来的滚动区', (tester) async {
      final key = GlobalKey<ScrollState>();
      var calls = 0;
      await tester.pumpWidget(
        app(
          CupertinoScrollView(
            largeTitle: 'Inbox',
            scrollKey: key,
            onRefresh: () async {
              calls++;
            },
            children: [for (var i = 0; i < 18; i++) SizedBox(height: 60, child: Div(child: 'Mail $i'))],
          ),
          version: version,
        ),
      );
      await tester.pumpAndSettle();
      final scroll = key.currentState!;
      expect(tester.widget<Scroll>(find.byKey(key)).scrollbar, isA<IosScrollbar>());
      expect(scroll.widget.refresher, isA<IosRefresher>());
      expect(tester.getTopLeft(label('Inbox').first).dy, greaterThanOrEqualTo(44));
      scroll.jumpTo(140);
      await tester.pumpAndSettle();
      expect(tester.getCenter(label('Inbox').first).dy, lessThan(44));
      scroll.scrollToStart();
      await tester.pumpAndSettle();
      scroll.showRefresh();
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(key.currentState, same(scroll));
    });
  }

  testWidgets('Sliver 导航栏固定在顶部，滚动条和大标题跟随外部滚动控制器', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        CupertinoScrollbar(
          thumbVisibility: true,
          controller: controller,
          child: CustomScrollView(
            controller: controller,
            slivers: const [
              CupertinoSliverNavigationBar(largeTitle: 'Cities', middle: 'Places'),
              SliverToBoxAdapter(child: SizedBox(height: 1800)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(label('Cities'), findsWidgets);
    expect(label('Places'), findsNothing);
    controller.jumpTo(140);
    await tester.pumpAndSettle();
    expect(tester.getCenter(label('Places').first).dy, lessThan(48));
    final finger = await tester.startGesture(const .new(796, 96));
    await tester.pump(const .new(milliseconds: 400));
    await finger.moveBy(const .new(0, 86));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(140));
  });

  testWidgets('Sliver 越界逐段点亮，刷新只执行一次，完成后收起且可再次触发', (tester) async {
    var calls = 0;
    final pending = Completer<void>();
    await tester.pumpWidget(
      app(
        CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            CupertinoSliverRefreshControl(
              refreshTriggerPullDistance: 75,
              onRefresh: () {
                calls++;
                return pending.future;
              },
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 1400, child: Div(child: 'Body')),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const .new(300, 110));
    await gesture.moveBy(const .new(0, 22));
    await gesture.moveBy(const .new(0, 32));
    await tester.pump();
    expect(calls, 0);
    expect(
      tester.widget<CupertinoActivityIndicator>(find.byType(CupertinoActivityIndicator)).progress,
      inExclusiveRange(0, 1),
    );
    await gesture.moveBy(const .new(0, 240));
    await tester.pump();
    await tester.pump();
    expect(calls, 1);
    await gesture.up();
    await tester.pump();
    await tester.pump(const .new(seconds: 2));
    await tester.pump();
    expect(calls, 1);
    expect(tester.getTopLeft(label('Body')).dy, closeTo(60, .2));
    pending.complete();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(label('Body')).dy, 0);
    await tester.dragFrom(const .new(300, 110), const .new(0, 230));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });
}
