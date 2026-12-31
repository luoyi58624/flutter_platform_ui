import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/cores.dart' show NoScrollbar, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart'
    show CustomViewport, SingleViewport, ViewportProbe, VirtualViewport;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// 计数仅针对同一个业务盒，不把复用已有图层的 paintChild 记作业务重绘。
class _Work {
  int builds = 0, creates = 0, layouts = 0, paints = 0, drops = 0;
  int get live => creates - drops;

  Widget box(Size size, {int row = 0, int column = 0}) {
    builds++;
    return _Probe(this, size, row, column);
  }

  ({int build, int create, int layout, int paint, int drop}) get sample =>
      (build: builds, create: creates, layout: layouts, paint: paints, drop: drops);
}

class _Probe extends LeafRenderObjectWidget {
  const _Probe(this.work, this.size, this.row, this.column);
  final _Work work;
  final Size size;
  final int row, column;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderProbe(work, size);
}

class _RenderProbe extends RenderBox {
  _RenderProbe(this.work, this.natural) {
    work.creates++;
  }

  final _Work work;
  final Size natural;
  final _ink = Paint()..color = const .new(0xff13579b);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(natural);

  @override
  void performLayout() {
    work.layouts++;
    size = computeDryLayout(constraints);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    work.paints++;
    context.canvas.drawRect(offset & size, _ink);
  }

  @override
  void dispose() {
    work.drops++;
    super.dispose();
  }
}

void main() {
  const window = Size(320, 240);
  Widget host(Widget child) => MediaQuery(
    data: const .new(size: window),
    child: Directionality(
      textDirection: .ltr,
      child: Center(
        child: SizedBox.fromSize(size: window, child: child),
      ),
    ),
  );

  /// 只从实际内容窗口计数，排除测试宿主和窗口外的输入、滚动条等装饰。
  ({int elements, int renders}) tree(Element root) {
    var elements = 0, renders = 0;
    void walkElements(Element element) {
      elements++;
      element.visitChildren(walkElements);
    }

    void walkRenders(RenderObject object) {
      renders++;
      object.visitChildren(walkRenders);
    }

    walkElements(root);
    walkRenders(root.renderObject!);
    return (elements: elements, renders: renders);
  }

  for (final boundary in [false, true]) {
    testWidgets('同窗同正文对比默认单项与单盒：外加业务重绘边界=$boundary', (tester) async {
      Future<({int elements, int renders})> measure(bool single) async {
        final work = _Work();
        final visits = <String, int>{};
        final probe = Builder(builder: (_) => work.box(const .new(320, 2400)));
        final item = boundary ? RepaintBoundary(child: probe) : probe;
        final view = single ? find.byType(SingleViewport) : find.byType(VirtualViewport);
        final body = find.byType(_Probe);
        await tester.pumpWidget(
          host(
            single
                ? Scroll.single(physics: .clamp, scrollbar: const NoScrollbar(), child: item)
                : Scroll(physics: .clamp, scrollbar: const NoScrollbar(), children: [item]),
          ),
        );
        final state = tester.state<ScrollState>(find.byType(Scroll));
        final box = tester.renderObject<RenderBox>(view);
        final nodes = tree(tester.element(view));
        expect(box.size, window);
        expect(state.maxScrollExtent, 2160);
        expect(work.creates, 1);
        expect(work.layouts, 1);
        final cold = work.sample;
        // 先预热一帧，随后每帧移动 32px 并在窗口中心执行相同的命中测试。
        state.jumpTo(32);
        await tester.pump();
        final warm = work.sample;
        ViewportProbe.onVisit = (phase) => visits[phase] = (visits[phase] ?? 0) + 1;
        try {
          for (var frame = 1; frame <= 32; frame++) {
            state.jumpBy(32);
            await tester.pump();
            box.hitTest(.new(), position: window.center(.zero));
            expect(tester.getTopLeft(body) - tester.getTopLeft(view), Offset(0, -32.0 * (frame + 1)));
          }
        } finally {
          ViewportProbe.onVisit = null;
        }
        expect(tree(tester.element(view)), nodes);
        expect(work.builds, warm.build);
        expect(work.creates, warm.create);
        expect(work.layouts, warm.layout);
        expect(work.drops, 0);
        if (boundary) expect(work.paints, warm.paint);
        if (single) {
          expect(visits, isEmpty);
        } else {
          expect(visits['draw'], 32);
        }
        debugPrint(
          'V7 ${single ? "single" : "default"} boundary=$boundary 320x240 body=320x2400 '
          'nodes=$nodes cold=$cold warm=$warm 32 frames: build/create/layout/drop +0 '
          'bodyPaint +${work.paints - warm.paint} segmentVisits=$visits',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        expect(work.live, 0);
        return nodes;
      }

      final mixed = await measure(false);
      final single = await measure(true);
      expect(single.elements, lessThan(mixed.elements));
      expect(single.renders, lessThan(mixed.renders));
    }, semanticsEnabled: false);
  }

  testWidgets('一万行表格的微移、换行和反复跨窗口远跳只保留当前行列', (tester) async {
    final work = _Work();
    const rowCount = 10000, columns = 100;
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var row = 0; row < rowCount; row++) {'id': row},
      ],
      columns: [
        for (var c = -1; c <= columns; c++)
          .new(
            key: c,
            title: 'C$c',
            fixed: c == -1
                ? .left
                : c == columns
                ? .right
                : null,
            width: c == -1 || c == columns ? 60 : 100,
            slotBuilder: (_, cell) => work.box(const .new(12, 12), row: cell.rowKey as int, column: c),
          ),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(Table(controller: controller, style: const .new(height: 240, headerHeight: 40, rowHeight: 40))),
    );
    final state = tester.state<ScrollState>(find.byType(Scroll));
    final cells = find.byType(_Probe, skipOffstage: false);
    final rows = RenderAbstractViewport.of(tester.renderObject(cells.first)) as RenderBox;
    final root = tester.element(
      find.byElementPredicate((e) => e is RenderObjectElement && identical(e.renderObject, rows)),
    );
    expect(find.byType(CustomViewport), findsOneWidget);
    expect(find.byType(VirtualViewport), findsNothing);
    expect(rows.size, const Size(320, 200));
    expect(state.maxScrollExtent, rowCount * 40 - 200);
    expect(state.dimensionsOf(.horizontal)!.max, columns * 100 - 200);
    final cold = work.sample;

    // 共 200px 高、200px 宽的非固定区域。错开行列起边后覆盖 6 × (3 + 2 固定) 个单元格。
    await state.scrollTo(x: 10, y: 5);
    await tester.pump();
    final upper = tree(root);
    var peakRows = 0, peakCells = 0;
    void checkWindow(int firstRow, int firstColumn) {
      final items = tester.widgetList<_Probe>(cells).toList();
      final mounted = items.map((cell) => cell.row).toSet();
      final visible = items.map((cell) => cell.column).toSet();
      expect(mounted, {for (var i = 0; i < 6; i++) firstRow + i});
      expect(visible, {-1, firstColumn, firstColumn + 1, firstColumn + 2, columns});
      expect(items.length, 30);
      expect(work.live, items.length);
      var rowBoxes = 0;
      rows.visitChildren((_) => rowBoxes++);
      expect(rowBoxes, mounted.length);
      final nodes = tree(root);
      expect(nodes.elements, lessThanOrEqualTo(upper.elements));
      expect(nodes.renders, lessThanOrEqualTo(upper.renders));
      if (rowBoxes > peakRows) peakRows = rowBoxes;
      if (items.length > peakCells) peakCells = items.length;
    }

    checkWindow(0, 0);
    final warm = work.sample;
    final target = find.byWidgetPredicate((w) => w is _Probe && w.row == 1 && w.column == 1);
    final before = tester.getTopLeft(target);
    state.jumpBy(3);
    await tester.pump();
    expect(tester.getTopLeft(target), before - const .new(0, 3));
    checkWindow(0, 0);
    expect(work.sample, warm, reason: '同窗微移只移动行图层，不新建、重排或重绘业务单元格');

    state.jumpBy(40);
    await tester.pump();
    checkWindow(1, 0);
    expect(work.creates - warm.create, 5);
    expect(work.drops - warm.drop, 5);
    final shifted = work.sample;

    // 交替远跳到不相交的窗口并返回。每帧都检查存活上界，而不只检查最终回到原位。
    for (var i = 0; i < 16; i++) {
      final row = i.isEven ? 9000 - i * 37 : 0;
      final column = i.isEven ? 90 - i * 3 : 0;
      await state.scrollTo(x: column * 100.0 + 10, y: row * 40.0 + 5);
      await tester.pump();
      checkWindow(row, column);
    }
    debugPrint(
      'V7 table rows=$rowCount columns=${columns + 2} 320x200 cold=$cold warm=$warm '
      '3px +0 oneRow=$shifted after16Jumps=${work.sample} peakRows=$peakRows peakCells=$peakCells '
      'bodyNodeBounds=$upper',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(work.live, 0);
  }, semanticsEnabled: false);
}
