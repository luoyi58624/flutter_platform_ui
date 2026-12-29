import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/src/cores/scroll/viewports/virtual/internal/render.dart'
    show ItemRenderBoundary, RenderVirtualItems;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/scroll.dart' show ScrollLayout;
import 'package:core_widgets/src/cores/scroll/viewport.dart' show ScrollViewport, VirtualViewport;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_finders.dart' show ElTextFinders;

Widget _host(Widget child) => Directionality(textDirection: .ltr, child: child);

void main() {
  testWidgets('默认按需滚动，显式 primary 时短列表也接受拖动', (tester) async {
    Future<bool> accepts(Scroll view) async {
      await tester.pumpWidget(_host(view));
      final state = tester.state<ScrollState>(find.byType(Scroll));
      return state.acceptsInput(state.axis);
    }

    const short = [Div(style: .new(height: 40))];
    expect(await accepts(.new(children: short)), isFalse);
    expect(await accepts(.new(primary: true, children: short)), isTrue);
    expect(await accepts(.new(children: const [Div(style: .new(height: 1200))])), isTrue);
  });

  testWidgets('主滚动区从键盘获得焦点后响应箭头、翻页和首尾键，停用后不再接管', (tester) async {
    final driver = GlobalKey<ScrollState>();
    Future<void> show(bool primary) => tester.pumpWidget(
      _host(Scroll(primary: primary, key: driver, physics: .clamp, children: const [SizedBox(height: 1800)])),
    );
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await show(true);
    final host = find.descendant(of: find.byType(Scroll), matching: find.byType(Div)).first;
    tester.widget<Div>(host).focusNode!.requestFocus();
    await tester.pump();
    await press(.arrowDown);
    expect(driver.currentState!.offset, 50);
    await press(.arrowRight);
    expect(driver.currentState!.offset, 50);
    await press(.pageDown);
    expect(driver.currentState!.offset, 560);
    await press(.end);
    expect(driver.currentState!.offset, 1200);
    await press(.home);
    expect(driver.currentState!.offset, 0);
    await show(false);
    expect(tester.widget<Div>(host).focusNode, isNull);
    await press(.arrowDown);
    expect(driver.currentState!.offset, 0);
  });

  testWidgets('默认 children 直接用盒布局，保留重绘边界、语义索引和间距', (tester) async {
    await tester.pumpWidget(
      _host(
        Scroll(
          spacing: 8,
          children: [
            Div(style: .new(height: 20), child: Text('a')),
            Div(style: .new(height: 20), child: Text('b')),
          ],
        ),
      ),
    );
    expect(find.byWidgetPredicate((widget) => widget is VirtualList || widget is Viewport), findsNothing);
    final items = tester.allRenderObjects.whereType<ItemRenderBoundary>();
    expect(items.map((item) => item.index), [0, 1]);
    expect(items.map((item) => item.isRepaintBoundary), everyElement(isTrue));
    expect(tester.getTopLeft(find.elText('b')).dy - tester.getTopLeft(find.elText('a')).dy, 28);
  });

  for (final reverse in [false, true]) {
    testWidgets('scrollCacheExtent 默认 250、自定义范围与视口倍数 reverse=$reverse', (tester) async {
      tester.view.physicalSize = Size(360, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = GlobalKey<ScrollState>();
      Future<int> mount(ScrollCacheExtent? cache, {bool omitted = false}) async {
        var builds = 0;
        Widget row(BuildContext context, int index) {
          builds++;
          return Div(style: .new(height: 50));
        }

        final sliver = omitted
            ? VirtualList.builder(itemCount: 1000, itemBuilder: row)
            : VirtualList.builder(scrollCacheExtent: cache!, itemCount: 1000, itemBuilder: row);
        await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
        await tester.pumpWidget(_host(Scroll(key: controller, reverse: reverse, children: [sliver])));
        final segment = tester.renderObject<RenderVirtualItems>(find.byType(VirtualList));
        expect(
          segment.constraints.cache,
          omitted
              ? 250
              : cache!.style == .pixel
              ? cache.value
              : 240 * cache.value,
        );
        expect(tester.takeException(), isNull);
        return builds;
      }

      final visible = await mount(.pixels(0));
      final cached = await mount(null, omitted: true);
      final viewportCache = await mount(.viewport(1));
      expect(visible, 5);
      expect(cached, 10);
      expect(viewportCache, 10);
    });
  }

  testWidgets('独立控制器、设备过滤、恢复参数和命中策略抵达自有滚动宿主', (tester) async {
    final controller = GlobalKey<ScrollState>();
    final behavior = ScrollBehavior().copyWith(dragDevices: {.stylus});
    await tester.pumpWidget(
      _host(
        Scroll(
          key: controller,
          scrollBehavior: behavior,
          dragStartBehavior: .down,
          restorationId: 'scroll-position',
          semanticChildCount: 2,
          hitTestBehavior: .translucent,
          children: [
            Div(style: .new(height: 900)),
            Div(style: .new(height: 900)),
          ],
        ),
      ),
    );
    expect(find.byType(Scrollable), findsNothing);
    expect(find.byType(Scroll), findsOneWidget);
    final scrollable = tester.widget<Scroll>(find.byType(Scroll));
    expect(controller.currentState, isNotNull);
    final host = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.event?.onVerticalDragStart != null));
    final viewport = tester.renderObject<ScrollViewport>(find.byType(VirtualViewport));
    expect(host.event!.config!.dragDevices, behavior.dragDevices);
    expect(viewport.effectiveContentDragDevices, behavior.dragDevices);
    expect(scrollable.scrollBehavior, behavior);
    expect(scrollable.dragStartBehavior, DragStartBehavior.down);
    expect(scrollable.restorationId, 'scroll-position');
    expect(scrollable.semanticChildCount, 2);
    expect(scrollable.hitTestBehavior, HitTestBehavior.translucent);
    controller.currentState!.jumpTo(100);
    await tester.pump();
    expect(Scroll.of(tester.element(find.byType(VirtualViewport))).offset, 100);

    // 不在设备表里的触摸不滚动；触控笔只经过事件引擎，.down 的起手位移恰好计入一次。
    final point = tester.getCenter(find.byType(Scroll));
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
      final drag = await tester.startGesture(point, kind: kind);
      await drag.moveBy(const .new(0, -40));
      await drag.up();
      await tester.pump();
      expect(controller.currentState!.offset, kind == .touch ? 100 : 140);
    }
  });

  testWidgets('从首项排列且 paintOrder 抵达视口', (tester) async {
    final center = ValueKey('center');
    await tester.pumpWidget(
      _host(
        Scroll(
          paintOrder: .lastIsTop,
          children: [
            SizedBox(child: Div(style: .new(height: 100))),
            SizedBox(
              key: center,
              child: Div(style: .new(height: 100)),
            ),
          ],
        ),
      ),
    );
    final viewport = tester.widget<VirtualViewport>(find.byType(VirtualViewport));
    expect(viewport.paintOrder, VirtualPaintOrder.lastIsTop);
    expect(tester.getTopLeft(find.byKey(center)).dy, 100);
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
                  event: .new(onTap: (_) => taps++),
                  child: Div(
                    style: .new(width: '100%', height: '100%'),
                  ),
                ),
              ),
              Positioned.fill(
                child: Scroll(hitTestBehavior: behavior, children: <Widget>[]),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(.new(100, 100));
      expect(taps, behavior == .opaque ? 0 : 1);
    });
  }
}
