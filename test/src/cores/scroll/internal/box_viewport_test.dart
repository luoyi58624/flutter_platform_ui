import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/scroll/internal/viewport.dart' show BoxScrollViewport, ScrollViewport;
import 'package:base_ui/src/cores/selection/core/boundary.dart' show SelectionItemVisibility;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {TextDirection direction = .ltr}) => Directionality(
  textDirection: direction,
  child: ScrollConfiguration(
    behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
    child: ElView(
      style: ElStyle(alignment: .topLeft),
      child: child,
    ),
  ),
);

ScrollController _controller() {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  return controller;
}

class _Probe extends LeafRenderObjectWidget {
  const _Probe(this.index, this.height, this.paints);

  final int index;
  final double height;
  final List<int> paints;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderProbe(this);
}

class _RenderProbe extends RenderBox {
  _RenderProbe(this.probe);
  final _Probe probe;
  int layouts = 0;

  @override
  void layout(Constraints constraints, {bool parentUsesSize = false}) {
    layouts++;
    super.layout(constraints, parentUsesSize: parentUsesSize);
  }

  @override
  void performLayout() {
    size = constraints.constrain(Size(30, probe.height));
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) => probe.paints.add(probe.index);
}

void main() {
  for (final axis in Axis.values) {
    testWidgets('主轴有界时撑满，无界时按内容、间距和内边距收缩 ${axis.name}', (tester) async {
      final controller = _controller();
      final vertical = axis == Axis.vertical;
      Widget scroll() => ElScroll(
        controller: controller,
        scrollDirection: axis,
        padding: .all(5),
        spacing: 6,
        children: [
          ElView(style: ElStyle(width: 20, height: 20)),
          ElView(style: ElStyle(width: 40, height: 40)),
        ],
      );
      final viewport = find.byType(BoxScrollViewport);
      await tester.pumpWidget(
        _host(
          ElView(
            style: ElStyle(width: 180, height: 150),
            child: ElView(
              style: ElStyle(alignment: Alignment.center),
              child: scroll(),
            ),
          ),
        ),
      );
      expect(tester.getSize(viewport), Size(180, 150));
      await tester.pumpWidget(_host(Flex(direction: axis, children: [scroll()])));
      final size = tester.getSize(viewport);
      expect(vertical ? size.height : size.width, 76);
      expect(controller.position.viewportDimension, 76);
      expect(controller.position.maxScrollExtent, 0);
      await tester.pumpWidget(_host(UnconstrainedBox(child: scroll())));
      expect(tester.getSize(viewport), vertical ? Size(50, 76) : Size(76, 50));
      expect(tester.takeException(), isNull);
    });

    for (final reverse in [false, true]) {
      testWidgets('离屏项定位与选区坐标同步 ${axis.name} reverse=$reverse', (tester) async {
        final controller = _controller();
        final vertical = axis == Axis.vertical;
        await tester.pumpWidget(
          _host(
            ElView(
              style: ElStyle(width: 100, height: 100),
              child: ElScroll(
                controller: controller,
                scrollDirection: axis,
                reverse: reverse,
                padding: .fromLTRB(7, 7, 11, 11),
                spacing: 5,
                children: [
                  for (var i = 0; i < 20; i++) ElView(key: ValueKey(i), style: ElStyle(width: 35, height: 35)),
                ],
              ),
            ),
          ),
        );
        final viewport = tester.renderObject<ScrollViewport>(find.byType(BoxScrollViewport));
        final visible = viewport as SelectionItemVisibility;
        final target = find.byKey(ValueKey(10));
        final box = tester.renderObject<RenderBox>(target);
        expect(controller.position.maxScrollExtent, 20 * 40 - 5 + 18 - 100);
        expect(visible.isSelectionItemAvailable(box, visibleOnly: true), isFalse);
        expect(visible.isSelectionItemAvailable(box, visibleOnly: false), isTrue);
        var notifications = 0;
        viewport.scrollOffsetListenable.addListener(() => notifications++);
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
        expect(controller.offset, (reverse ? 11 : 7) + 400 - 32.5);
        expect(notifications, greaterThan(0));
        expect(visible.isSelectionItemAvailable(box, visibleOnly: true), isTrue);
        expect(tester.getCenter(target), vertical ? Offset(48, 50) : Offset(50, 48));
        await tester.pump();
        expect(viewport.applySelectionAutoScrollDelta(50), 50);
        expect(viewport.debugNeedsLayout, isFalse);
        await tester.pump();
        expect(tester.getCenter(target), vertical ? Offset(48, reverse ? 100 : 0) : Offset(reverse ? 100 : 0, 48));
        box.showOnScreen();
        await tester.pumpAndSettle();
        expect(controller.offset, (reverse ? 11 : 7) + 400);
      });
    }
  }

  for (final uniform in [false, true]) {
    testWidgets('仅绘制与视口相交的子项，跳转不重排视口或子项 uniform=$uniform', (tester) async {
      final controller = _controller();
      final paints = <int>[];
      await tester.pumpWidget(
        _host(
          ElView(
            style: ElStyle(width: 180, height: 100),
            child: ElScroll(
              controller: controller,
              children: [for (var i = 0; i < 100; i++) _Probe(i, uniform ? 50 : (i.isEven ? 30 : 70), paints)],
            ),
          ),
        ),
      );
      final viewport = tester.renderObject<RenderBox>(find.byType(BoxScrollViewport));
      expect(viewport, isA<RenderAbstractViewport>());
      expect(viewport, isNot(isA<RenderViewportBase>()));
      expect(tester.allRenderObjects.whereType<RenderSliver>(), isEmpty);
      final boxes = tester.renderObjectList<_RenderProbe>(find.byType(_Probe)).toList();
      expect(boxes, hasLength(100));
      expect(boxes.map((box) => box.layouts), everyElement(1));
      expect(paints, [0, 1]);
      paints.clear();
      controller.jumpTo(4200);
      expect(viewport.debugNeedsLayout, isFalse);
      expect(find.byWidgetPredicate((widget) => widget is _Probe && widget.index == 84).hitTestable(), findsOneWidget);
      await tester.pump();
      expect(paints, [84, 85]);
      paints.clear();
      controller.jumpTo(4200.25);
      await tester.pump();
      expect(paints, [86], reason: '只重绘新露出的 0.25 像素所在项，复用其余项的图层');
      expect(boxes.map((box) => box.layouts), everyElement(1));
    });
  }

  testWidgets('有键子项重排后复用节点，内容尺寸和间距变化时更新坐标', (tester) async {
    final controller = _controller();
    final height = ValueNotifier(80.0);
    addTearDown(height.dispose);
    final first = ValueListenableBuilder(
      key: ValueKey('first'),
      valueListenable: height,
      builder: (_, value, _) => ElView(style: ElStyle(height: value)),
    );
    final second = ElView(key: ValueKey('second'), style: ElStyle(height: 100));
    Widget page(List<Widget> children, double spacing) => _host(
      ElView(
        style: ElStyle(width: 200, height: 100),
        child: ElScroll(controller: controller, spacing: spacing, children: children),
      ),
    );
    await tester.pumpWidget(page([first, second], 10));
    final finder = find.byKey(ValueKey('first'));
    final element = tester.element(finder);
    expect(controller.position.maxScrollExtent, 90);
    height.value = 120;
    await tester.pump();
    expect(controller.position.maxScrollExtent, 130);
    await tester.pumpWidget(page([second, first], 5));
    expect(tester.element(finder), same(element));
    expect(tester.getTopLeft(finder).dy, 105);
    expect(controller.position.maxScrollExtent, 125);
    expect(tester.widgetList<IndexedSemantics>(find.byType(IndexedSemantics)).map((item) => item.index), [0, 1]);
  });

  testWidgets('RTL 横向列表从右侧起点扣除方向性内边距', (tester) async {
    final controller = _controller();
    await tester.pumpWidget(
      _host(
        ElView(
          style: ElStyle(width: 200, height: 100),
          child: ElScroll(
            controller: controller,
            scrollDirection: .horizontal,
            padding: EdgeInsetsDirectional.only(start: 10, end: 7),
            children: [
              ElView(key: ValueKey('first'), style: ElStyle(width: 40)),
              ElView(style: ElStyle(width: 200)),
            ],
          ),
        ),
        direction: .rtl,
      ),
    );
    expect(tester.getTopRight(find.byKey(ValueKey('first'))), Offset(190, 0));
    expect(controller.position.maxScrollExtent, 57);
    controller.jumpTo(20);
    await tester.pump();
    expect(tester.getTopRight(find.byKey(ValueKey('first'))), Offset(210, 0));
  });

  testWidgets('空列表、零尺寸项和间距本身不会产生额外的绘制或命中', (tester) async {
    final controller = _controller();
    final paints = <int>[];
    Widget page(List<Widget> children) => _host(
      ElView(
        style: ElStyle(width: 100, height: 20),
        child: ElScroll(controller: controller, spacing: 20, children: children),
      ),
    );
    await tester.pumpWidget(page([]));
    expect(controller.position.maxScrollExtent, 0);
    await tester.pumpWidget(page([_Probe(0, 0, paints), _Probe(1, 20, paints), _Probe(2, 20, paints)]));
    expect(paints, isEmpty);
    expect(controller.position.maxScrollExtent, 60);
    controller.jumpTo(40);
    await tester.pump();
    expect(paints, isEmpty);
    controller.jumpTo(60);
    await tester.pump();
    expect(paints, [2]);
    await tester.pumpWidget(page([]));
    expect(controller.offset, 0);
    expect(controller.position.maxScrollExtent, 0);
  });
}
