import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show MultiScrollViewport, ScrollViewport;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_finders.dart' show ElTextFinders;

Widget _host(Widget child) => Directionality(textDirection: TextDirection.ltr, child: child);

void main() {
  testWidgets('默认按需滚动，显式 primary 时短列表也接受拖动', (tester) async {
    Future<bool> accepts(Scroll view) async {
      await tester.pumpWidget(_host(view));
      final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
      return position.physics.shouldAcceptUserOffset(position);
    }

    const short = [Div(style: Style(height: 40))];
    expect(await accepts(Scroll(children: short)), isFalse);
    expect(await accepts(Scroll(primary: true, children: short)), isTrue);
    expect(await accepts(Scroll(children: const [Div(style: Style(height: 1200))])), isTrue);
  });

  testWidgets('默认 children 直接用盒布局，保留重绘边界、语义索引和间距', (tester) async {
    await tester.pumpWidget(
      _host(
        Scroll(
          spacing: 8,
          children: [
            Div(style: Style(height: 20), child: Text('a')),
            Div(style: Style(height: 20), child: Text('b')),
          ],
        ),
      ),
    );
    expect(find.byWidgetPredicate((widget) => widget is SliverList || widget is Viewport), findsNothing);
    final items = tester.widgetList<IndexedSemantics>(find.byType(IndexedSemantics));
    expect(items.map((item) => item.index), [0, 1]);
    expect(items.map((item) => item.child), everyElement(isA<RepaintBoundary>()));
    expect(tester.getTopLeft(find.elText('b')).dy - tester.getTopLeft(find.elText('a')).dy, 28);
  });

  for (final shrinkWrap in [false, true]) {
    testWidgets('scrollCacheExtent 默认 250、自定义范围与视口倍数 shrinkWrap=$shrinkWrap', (tester) async {
      tester.view.physicalSize = Size(360, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Future<int> mount(ScrollCacheExtent? cache, {bool omitted = false}) async {
        var builds = 0;
        final sliver = SliverList.builder(
          itemCount: 1000,
          itemBuilder: (_, i) {
            builds++;
            return Div(style: Style(height: 50));
          },
        );
        await tester.pumpWidget(Div(style: Style(width: 0, height: 0)));
        await tester.pumpWidget(
          _host(
            omitted
                ? Scroll.sliver(controller: controller, shrinkWrap: shrinkWrap, slivers: [sliver])
                : Scroll.sliver(
                    controller: controller,
                    shrinkWrap: shrinkWrap,
                    scrollCacheExtent: cache,
                    slivers: [sliver],
                  ),
          ),
        );
        final viewport = tester.renderObject<RenderViewportBase>(
          find.byWidgetPredicate((w) => shrinkWrap ? w is ShrinkWrappingViewport : w is Viewport),
        );
        expect(viewport.scrollCacheExtent.value, omitted ? 250 : cache!.value);
        expect(tester.takeException(), isNull);
        return builds;
      }

      final visible = await mount(ScrollCacheExtent.pixels(0));
      final cached = await mount(null, omitted: true);
      final viewportCache = await mount(ScrollCacheExtent.viewport(1));
      expect(visible, 5);
      expect(cached, 10);
      expect(viewportCache, 10);
    });
  }

  testWidgets('primary 继承控制器，标准输入与恢复参数抵达 Scrollable', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final behavior = ScrollBehavior().copyWith(dragDevices: {PointerDeviceKind.stylus});
    await tester.pumpWidget(
      _host(
        PrimaryScrollController(
          controller: controller,
          child: Scroll(
            primary: true,
            scrollBehavior: behavior,
            dragStartBehavior: DragStartBehavior.down,
            restorationId: 'scroll-position',
            semanticChildCount: 2,
            hitTestBehavior: HitTestBehavior.translucent,
            children: [
              Div(style: Style(height: 900)),
              Div(style: Style(height: 900)),
            ],
          ),
        ),
      ),
    );
    final scrollable = tester.widget<Scrollable>(find.byType(Scrollable));
    expect(controller.hasClients, isTrue);
    final host = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.event?.onVerticalDragStart != null));
    final viewport = tester.renderObject<ScrollViewport>(find.byType(MultiScrollViewport));
    expect(host.event!.config!.dragDevices, behavior.dragDevices);
    expect(viewport.effectiveContentDragDevices, behavior.dragDevices);
    expect(scrollable.scrollBehavior!.dragDevices, isEmpty, reason: 'SDK 保留滚动语义，但不再处理物理拖动');
    expect(
      scrollable.scrollBehavior!.getPlatform(tester.element(find.byType(Scrollable))),
      behavior.getPlatform(tester.element(find.byType(Scrollable))),
    );
    expect(scrollable.dragStartBehavior, DragStartBehavior.down);
    expect(scrollable.restorationId, 'scroll-position');
    expect(scrollable.semanticChildCount, 2);
    expect(scrollable.hitTestBehavior, HitTestBehavior.translucent);
    controller.jumpTo(100);
    await tester.pump();
    expect(Scrollable.of(tester.element(find.byType(IndexedSemantics).first)).position.pixels, 100);

    // 不在设备表里的触摸不滚动；触控笔只经过事件引擎，.down 的起手位移恰好计入一次。
    final point = tester.getCenter(find.byType(Scrollable));
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
      final drag = await tester.startGesture(point, kind: kind);
      await drag.moveBy(const Offset(0, -40));
      await drag.up();
      await tester.pump();
      expect(controller.offset, kind == .touch ? 100 : 140);
    }
  });

  testWidgets('center、anchor 与 paintOrder 抵达视口', (tester) async {
    final center = ValueKey('center');
    await tester.pumpWidget(
      _host(
        Scroll.sliver(
          center: center,
          anchor: .5,
          paintOrder: SliverPaintOrder.lastIsTop,
          slivers: [
            SliverToBoxAdapter(child: Div(style: Style(height: 100))),
            SliverToBoxAdapter(
              key: center,
              child: Div(style: Style(height: 100)),
            ),
          ],
        ),
      ),
    );
    final viewport = tester.widget<Viewport>(find.byWidgetPredicate((w) => w is Viewport));
    expect(viewport.center, center);
    expect(viewport.anchor, .5);
    expect(viewport.paintOrder, SliverPaintOrder.lastIsTop);
    final render = tester.renderObject<RenderViewport>(find.byWidgetPredicate((w) => w is Viewport));
    expect(render.anchor, .5);
    expect(render.paintOrder, SliverPaintOrder.lastIsTop);
  });

  for (final behavior in HitTestBehavior.values) {
    testWidgets('空白视口命中行为 $behavior', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          Stack(
            children: [
              Positioned.fill(
                child: Div(
                  event: Event(onTap: (_) => taps++),
                  child: Div(
                    style: Style(width: '100%', height: '100%'),
                  ),
                ),
              ),
              Positioned.fill(
                child: Scroll(hitTestBehavior: behavior, children: []),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(Offset(100, 100));
      expect(taps, behavior == HitTestBehavior.opaque ? 0 : 1);
    });
  }
}
