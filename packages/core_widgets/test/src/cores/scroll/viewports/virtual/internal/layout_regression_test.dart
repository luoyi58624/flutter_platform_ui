import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewports/virtual/internal/items.dart';
import 'package:core_widgets/src/cores/scroll/viewports/virtual/internal/layout.dart';
import 'package:flutter_test/flutter_test.dart';

class _LayoutWork {
  int candidates = 0;
  int queries = 0;
  int measurements = 0;
}

// 在真实布局算法外记录候选工作量，不把诊断计数加入组件 API。
class _CountedSpec extends VirtualLayoutSpec {
  // ignore: prefer_const_constructors_in_immutables
  _CountedSpec(this.delegate, this.work);

  final VirtualLayoutSpec delegate;
  final _LayoutWork work;

  @override
  VirtualLayout createLayout() => _CountedLayout(delegate.createLayout(), work);
}

class _CountedLayout extends VirtualLayout {
  _CountedLayout(this.delegate, this.work);

  final VirtualLayout delegate;
  final _LayoutWork work;

  @override
  void rebuild(int count, VirtualConstraints constraints) => delegate.sync(count, constraints, force: true);

  @override
  bool get usesEstimates => delegate.usesEstimates;

  @override
  bool get orderedPositions => delegate.orderedPositions;

  @override
  BoxConstraints childConstraints(VirtualConstraints constraints) => delegate.childConstraints(constraints);

  @override
  double get total => delegate.total;

  @override
  double startOf(int index) => delegate.startOf(index);

  @override
  double crossOf(int index, Size childSize, VirtualConstraints constraints) =>
      delegate.crossOf(index, childSize, constraints);

  @override
  List<int> indicesIn(double start, double end) {
    final result = delegate.indicesIn(start, end);
    work.queries++;
    work.candidates += result.length;
    return result;
  }

  @override
  (int, int) unitOf(int index) => delegate.unitOf(index);

  @override
  bool measure(int index, double extent) {
    work.measurements++;
    return delegate.measure(index, extent);
  }

  @override
  int? anchorAt(double pixels) => delegate.anchorAt(pixels);

  @override
  void beginRetain() => delegate.beginRetain();

  @override
  void retain(int index) => delegate.retain(index);
}

class _CountedItems extends BuilderItems {
  _CountedItems(super.items, _LayoutWork work) : spec = _CountedSpec(items.spec, work);

  @override
  final VirtualLayoutSpec spec;
}

void _size(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(320, 240);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  testWidgets('定高网格直接使用首次查询的窗口，不校准已知行高', (tester) async {
    _size(tester);
    final work = _LayoutWork();
    final grid = VirtualGrid.builder(
      crossAxisCount: 2,
      mainAxisExtent: 40,
      scrollCacheExtent: const .pixels(0),
      itemCount: 100,
      itemBuilder: (_, i) => SizedBox(key: ValueKey(i)),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(children: [_CountedItems(grid, work)]),
      ),
    );
    expect(tester.getBottomRight(find.byKey(const ValueKey(11))), const Offset(320, 240));
    expect((work.queries, work.measurements), (1, 0));
  });

  for (final kind in ['list', 'grid', 'masonry']) {
    testWidgets('$kind children 只切换 RTL 也更新可见与离屏条目的交叉轴坐标', (tester) async {
      _size(tester);
      final children = [
        for (var index = 0; index < 20; index++) Div(key: ValueKey(index), style: .new(width: 80, height: 40)),
      ];
      final segment = switch (kind) {
        'list' => VirtualList(children: children),
        'grid' => VirtualGrid(crossAxisCount: 2, children: children),
        _ => VirtualMasonry(crossAxisCount: 2, children: children),
      };
      final scroll = Scroll(children: [segment]);
      Widget host(TextDirection direction) => Directionality(textDirection: direction, child: scroll);

      await tester.pumpWidget(host(.ltr));
      final initial = [
        for (final index in [0, 19]) tester.getRect(find.byKey(ValueKey(index))),
      ];
      expect(initial.first.left, 0);

      // 保留相同的滚动容器、Sliver 和固定盒子，只让视口接收新的交叉轴方向。
      await tester.pumpWidget(host(.rtl));
      for (var i = 0; i < 2; i++) {
        final actual = tester.getRect(find.byKey(ValueKey(i == 0 ? 0 : 19)));
        expect(actual, Rect.fromLTWH(320 - initial[i].right, initial[i].top, initial[i].width, initial[i].height));
      }

      await tester.pumpWidget(host(.ltr));
      expect(tester.getRect(find.byKey(ValueKey(0))), initial.first);
      expect(tester.getRect(find.byKey(ValueKey(19))), initial.last);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('瀑布流向前滑一行，只测量两列中新进窗口的卡片', (tester) async {
    _size(tester);
    final work = _LayoutWork();
    final controller = GlobalKey<ScrollState>();
    final items = VirtualMasonry.builder(
      scrollCacheExtent: const .pixels(0),
      itemCount: 100000,
      crossAxisCount: 2,
      itemBuilder: (_, i) => SizedBox(key: ValueKey(i), height: 40),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(key: controller, children: [_CountedItems(items, work)]),
      ),
    );
    final before = work.measurements;
    controller.currentState!.jumpTo(40);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const ValueKey(2))).dy, 0);
    expect(tester.getBottomRight(find.byKey(const ValueKey(13))).dy, 240);
    expect(work.measurements - before, 2);
  });

  for (final kind in ['list', 'grid']) {
    testWidgets('$kind 新行比首行矮时只补足尾部，不重复测量重叠区', (tester) async {
      _size(tester);
      final log = _LayoutWork();
      final controller = GlobalKey<ScrollState>();
      final columns = kind == 'list' ? 1 : 3;
      Widget item(BuildContext context, int i) =>
          SizedBox(key: ValueKey(i), height: i ~/ columns < 3 ? 80 : (i % columns + 1) * 12 / columns);

      final items = columns == 1
          ? VirtualList.builder(scrollCacheExtent: const .pixels(0), itemCount: 100000, itemBuilder: item)
          : VirtualGrid.builder(
              scrollCacheExtent: const .pixels(0),
              crossAxisCount: columns,
              itemCount: 100000,
              itemBuilder: item,
            );
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Scroll(key: controller, children: [_CountedItems(items, log)]),
        ),
      );
      final measurements = log.measurements;
      controller.currentState!.jumpTo(72);
      await tester.pump();
      // 原来 3 行每行 80；上移 72 后刚好再补 6 行，每行最高 12。
      expect(tester.getBottomRight(find.byKey(ValueKey(9 * columns - 1))).dy, 240);
      expect(find.byKey(ValueKey(9 * columns)), findsNothing);
      expect(log.measurements - measurements, 6 * columns);
    });

    testWidgets('$kind 自然尺寸补测不会反复生成和扫描零高条目的完整前缀', (tester) async {
      _size(tester);
      final work = _LayoutWork();
      final count = 240;
      var built = 0;
      Widget item(BuildContext context, int index) {
        built++;
        return Div(key: ValueKey(index), style: .new(height: 0));
      }

      final original = switch (kind) {
        'list' => VirtualList.builder(scrollCacheExtent: const .pixels(0), itemCount: count, itemBuilder: item),
        _ => VirtualGrid.builder(
          scrollCacheExtent: const .pixels(0),
          crossAxisCount: 3,
          itemCount: count,
          itemBuilder: item,
        ),
      };
      final controller = GlobalKey<ScrollState>();
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Scroll(key: controller, children: [_CountedItems(original, work)]),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(built, count);
      expect(controller.currentState!.maxScrollExtent, 0);
      expect(work.measurements, lessThanOrEqualTo(count * 2));
      expect(
        work.candidates,
        lessThanOrEqualTo(count * 4),
        reason: '候选项累计 ${work.candidates}，查询 ${work.queries} 次；补测应按条目或整行推进，不能反复扫描已测前缀。',
      );
    });
  }
}
