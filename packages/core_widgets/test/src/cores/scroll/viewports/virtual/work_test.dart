import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show ViewportProbe;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// 分开计算业务 build、layout 调用、挂卸和视口提交绘制；缓存图层不一定调用子 paint。
class _Work {
  int builds = 0, layouts = 0, mounts = 0, drops = 0;
  final counts = <String, int>{};

  void record(String phase) => counts[phase] = (counts[phase] ?? 0) + 1;

  Widget row() => Builder(
    builder: (_) {
      builds++;
      return _Row(this);
    },
  );
}

class _Row extends LeafRenderObjectWidget {
  const _Row(this.work);
  final _Work work;
  @override
  RenderBox createRenderObject(BuildContext context) => _RenderRow(work);
}

class _RenderRow extends RenderBox {
  _RenderRow(this.work) {
    work.mounts++;
  }
  final _Work work;

  @override
  void layout(Constraints constraints, {bool parentUsesSize = false}) {
    work.layouts++;
    super.layout(constraints, parentUsesSize: parentUsesSize);
  }

  @override
  void performLayout() => size = constraints.constrain(.new(160, 40));

  @override
  void dispose() {
    work.drops++;
    super.dispose();
  }
}

void main() {
  for (final count in [100, 1000, 10000]) {
    for (final mixed in [false, true]) {
      testWidgets('V3 n=$count mixed=$mixed', (tester) async {
        final work = _Work();
        final driver = GlobalKey<ScrollState>();
        final rows = <Widget>[
          for (var i = 0; i < count; i++) work.row(),
          if (mixed)
            VirtualList.builder(
              scrollCacheExtent: const .pixels(0),
              itemCount: 100000,
              itemExtent: 40,
              itemBuilder: (_, _) => work.row(),
            ),
        ];
        await tester.pumpWidget(
          Directionality(
            textDirection: .ltr,
            child: Scroll(key: driver, scrollbar: const NoScrollbar(), children: rows),
          ),
        );
        final viewport = tester.renderObject<RenderBox>(
          find.byWidgetPredicate((w) => w is MultiChildRenderObjectWidget && w.children.length == rows.length),
        );
        expect(viewport.size.height, 600);
        final initial = (work.builds, work.layouts, work.mounts, work.drops);
        ViewportProbe.onVisit = work.record;
        addTearDown(() => ViewportProbe.onVisit = null);
        for (var i = 1; i <= 32; i++) {
          work.counts.clear();
          driver.currentState!.jumpTo(i * 40);
          await tester.pump();
          viewport.hitTest(.new(), position: const .new(100, 100));
          work.counts.remove('semantics');
          var semantics = 0, visible = 0;
          viewport.visitChildrenForSemantics((child) {
            semantics++;
            if (viewport.paintsChild(child)) visible++;
          });
          // 普通常驻项不再受懒段的零预算影响，读屏在两端各覆盖 250px（7 个整行或部分行）。
          expect(visible, 15);
          expect(semantics, 15 + i.clamp(0, 7) + 7);
          expect(work.counts['draw'], 15);
          expect(work.counts['paint'], inInclusiveRange(15, 17));
          expect(work.counts['hit'], inInclusiveRange(15, 17));
          expect(work.counts['semantics'], inInclusiveRange(semantics, semantics + 1));
          expect((work.builds, work.layouts, work.mounts, work.drops), initial);
        }
        debugPrint('V3 n=$count mixed=$mixed 32 frames: ${work.counts}; build/layout/mount/drop +0');
      }, semanticsEnabled: false);
    }
  }

  testWidgets('V4 缓存覆盖时不触发虚拟子项创建、布局和回收', (tester) async {
    final work = _Work();
    final driver = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          key: driver,
          children: [VirtualList.builder(itemCount: 100000, itemExtent: 40, itemBuilder: (_, _) => work.row())],
        ),
      ),
    );
    final initial = (work.builds, work.layouts, work.mounts, work.drops);
    expect(work.builds, greaterThan(15));
    for (final delta in [1.0, 10, 20, 2]) {
      driver.currentState!.jumpTo(delta.toDouble());
      await tester.pump();
      expect((work.builds, work.layouts, work.mounts, work.drops), initial);
    }
  });

  testWidgets('闲置的框选区域不会让缓存内平移重复进入混排布局', (tester) async {
    final work = _Work();
    final driver = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: BoxSelection(
          child: Scroll(
            key: driver,
            children: [VirtualList.builder(itemCount: 1000, itemExtent: 40, itemBuilder: (_, _) => work.row())],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    ViewportProbe.onVisit = work.record;
    addTearDown(() => ViewportProbe.onVisit = null);
    for (var i = 0; i < 8; i++) {
      driver.currentState!.jumpBy(1);
      await tester.pump();
    }
    expect(work.counts['layout'], isNull);
    expect(driver.currentState!.offset, 8);
  });

  testWidgets('千段之后的列表追加只更新末段长度，清空改变间距时才重建目录', (tester) async {
    final driver = GlobalKey<ScrollState>();
    final count = ValueNotifier(2);
    addTearDown(count.dispose);
    final work = _Work();
    ViewportProbe.onVisit = work.record;
    addTearDown(() => ViewportProbe.onVisit = null);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          key: driver,
          spacing: 1,
          children: [
            ...List<Widget>.filled(1000, const SizedBox(height: 10)),
            ValueListenableBuilder(
              valueListenable: count,
              builder: (_, n, _) =>
                  VirtualList.builder(itemCount: n, itemExtent: 40, itemBuilder: (_, _) => work.row()),
            ),
          ],
        ),
      ),
    );
    final scroll = driver.currentState!;
    final initial = scroll.maxScrollExtent;
    expect(work.counts['reset'], 1);
    count.value++;
    await tester.pump();
    expect(scroll.maxScrollExtent, initial + 40);
    expect(work.counts['reset'], 1);
    count.value = 0;
    await tester.pump();
    expect(scroll.maxScrollExtent, initial - 81);
    expect(work.counts['reset'], 2);
    expect(work.mounts, 0);
  }, semanticsEnabled: false);

  testWidgets('持续拖动有空闲帧时不将尾行销毁集中到新行挂载帧', (tester) async {
    final work = _Work();
    final driver = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          key: driver,
          initialPixels: 576,
          dragStartBehavior: .down,
          children: [VirtualList.builder(itemCount: 100000, itemExtent: 72, itemBuilder: (_, _) => work.row())],
        ),
      ),
    );
    final drag = await tester.startGesture(const .new(200, 540));
    var simultaneous = 0;
    final initial = work.mounts;
    for (var i = 0; i < 48; i++) {
      final mounts = work.mounts, drops = work.drops;
      await drag.moveBy(const .new(0, -48));
      await tester.pump(const .new(milliseconds: 16));
      if (work.mounts > mounts && work.drops > drops) simultaneous++;
      expect(work.mounts - work.drops, lessThanOrEqualTo(17));
    }
    await drag.up();
    expect(driver.currentState!.offset, 576 + 48 * 48);
    expect(work.mounts - initial, inInclusiveRange(29, 33));
    expect(simultaneous, lessThanOrEqualTo(2));
  });

  testWidgets('V5 插删锚点、越界行号、同段取消与卸载', (tester) async {
    final driver = GlobalKey<ScrollState>();
    Future<void> mount(int count) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          key: driver,
          children: [
            VirtualList.builder(
              itemCount: count,
              itemExtent: 40,
              itemBuilder: (_, i) => SizedBox(key: ValueKey(i), height: 40),
            ),
          ],
        ),
      ),
    );
    await mount(100);
    final rows = driver.currentState!;
    final last = rows.jumpToIndex(999);
    await tester.pump();
    expect(await last, isTrue);
    expect(driver.currentState!.offset, 3400);
    final start = rows.jumpToIndex(-1);
    await tester.pump();
    expect(await start, isTrue);
    expect(driver.currentState!.offset, 0);
    driver.currentState!.jumpTo(800);
    await tester.pump();
    rows.notifyItemsInserted(4, 3);
    await mount(103);
    expect(driver.currentState!.offset, 920);
    rows.notifyItemsRemoved(3, 2);
    await mount(101);
    expect(driver.currentState!.offset, 840);
    final cancel = rows.jumpToIndex(30);
    rows.stop();
    expect(await cancel, isFalse);
    final removed = rows.jumpToIndex(80);
    await tester.pumpWidget(const SizedBox());
    expect(await removed, isFalse);
    expect(rows.hasList(), isFalse);
  });
}
