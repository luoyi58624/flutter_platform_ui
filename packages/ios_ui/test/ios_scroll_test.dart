import 'dart:async';

import 'package:core_widgets/cores.dart' show Div, IosRefresher, Scroll, ScrollState;
import 'package:core_widgets/cores.dart' as core show IosScrollbar;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Widget app(Widget child, {IosVersion version = .ios26}) {
    Components.instance = IosComponents(version: version);
    return App(
      child: IosApp(home: Scaffold(body: child)),
    );
  }

  for (final version in IosVersion.values) {
    testWidgets('$version 大标题随 Scroll 折叠，刷新期间保留原来的滚动区', (tester) async {
      final key = GlobalKey<ScrollState>();
      var calls = 0;
      await tester.pumpWidget(
        app(
          IosScrollView(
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
      expect(tester.widget<Scroll>(find.byKey(key)).scrollbar, isA<core.IosScrollbar>());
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
        IosScrollbar(
          thumbVisibility: true,
          controller: controller,
          child: IosSliverScrollView(
            controller: controller,
            showScrollbar: false,
            slivers: const [
              IosSliverNavigationBar(largeTitle: 'Cities', middle: 'Places'),
              SliverToBoxAdapter(child: SizedBox(height: 1800)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(IosScrollbar), findsOneWidget);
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

  testWidgets('Sliver 内置滚动条支持拖动，临时隐藏仍保留滚动位置', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget view(bool show) => app(
      IosSliverScrollView(
        controller: controller,
        showScrollbar: show,
        slivers: const [SliverToBoxAdapter(child: SizedBox(height: 1800))],
      ),
    );
    await tester.pumpWidget(view(true));
    await tester.pumpAndSettle();
    controller.jumpTo(140);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 260));
    final finger = await tester.startGesture(const .new(796, 96));
    await tester.pump(const .new(milliseconds: 400));
    await finger.moveBy(const .new(0, 86));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    final offset = controller.offset;
    expect(offset, greaterThan(140));
    for (final show in [false, true]) {
      await tester.pumpWidget(view(show));
      await tester.pumpAndSettle();
      expect(find.byType(IosScrollbar), show ? findsOneWidget : findsNothing);
      expect(controller.offset, closeTo(offset, .01));
    }
  });

  testWidgets('短 Sliver 列表仍可回弹刷新，默认滑块绑定视口实际使用的控制器', (tester) async {
    var calls = 0;
    final primary = ScrollController();
    addTearDown(primary.dispose);
    final external = ScrollController();
    addTearDown(external.dispose);
    for (final usePrimary in [true, false]) {
      await tester.pumpWidget(
        app(
          PrimaryScrollController(
            controller: primary,
            child: IosSliverScrollView(
              primary: usePrimary,
              controller: usePrimary ? null : external,
              slivers: [
                IosSliverRefreshControl(
                  onRefresh: () async {
                    calls++;
                  },
                ),
                const IosSliverNavigationBar(largeTitle: 'Inbox'),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final slider = tester.widget<IosScrollbar>(find.byType(IosScrollbar));
      expect(slider.controller, same(usePrimary ? primary : external));
      expect(slider.controller!.position.maxScrollExtent, 0);
      expect((usePrimary ? external : primary).hasClients, isFalse);
      final before = calls;
      await tester.dragFrom(const .new(220, 170), const .new(0, 320));
      await tester.pumpAndSettle();
      expect(calls, before + 1);
      expect(slider.controller!.offset, closeTo(0, .1));
    }
  });

  testWidgets('Sliver 越界逐段点亮，刷新只执行一次，完成后收起且可再次触发', (tester) async {
    var calls = 0;
    final pending = Completer<void>();
    await tester.pumpWidget(
      app(
        IosSliverScrollView(
          slivers: [
            IosSliverRefreshControl(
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
    expect(tester.widget<IosActivityIndicator>(find.byType(IosActivityIndicator)).progress, inExclusiveRange(0, 1));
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
