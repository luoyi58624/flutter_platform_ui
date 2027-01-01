import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  Finder row(int value) => find.byKey(ValueKey(value));
  late List<int> order;
  late Set<int> selected;
  late StateSetter update;
  late bool locked;
  late List<(int, int)> moves;

  Future<void> mount(WidgetTester t, {int length = 15, ValueChanged<int>? onActivate}) async {
    order = List.generate(length, (i) => i);
    locked = false;
    selected = {0};
    moves = [];
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 146,
          child: StatefulBuilder(
            builder: (context, set) {
              update = set;
              return WinDragListBox<int>(
                rowHeight: 24,
                options: [for (final i in order) .new(value: i, label: '文件$i', disabled: i == 4)],
                selected: selected,
                onChanged: (v) => set(() => selected = v),
                onActivate: onActivate,
                onReorder: locked
                    ? null
                    : (value, index) => set(() {
                        moves.add((value, index));
                        order.remove(value);
                        order.insert(index, value);
                      }),
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<TestGesture> drag(WidgetTester t, int from, Offset end) async {
    final g = await t.startGesture(t.getCenter(row(from)), kind: .mouse);
    await g.moveTo(end);
    await t.pump();
    return g;
  }

  testWidgets('重排后的旧行操作不能选中或移动原下标的新文件', (t) async {
    await mount(t);
    final actions = t.widget<Div>(row(1)).semantics!.properties;
    update(() => order.insert(0, order.removeAt(1)));
    await t.pumpAndSettle();
    actions.onTap!();
    actions.onIncrease!();
    actions.onDecrease!();
    expect(selected, {0});
    expect(moves, isEmpty);

    final next = t.widget<Div>(row(1)).semantics!.properties;
    await t.pumpWidget(const SizedBox.shrink());
    next.onTap!();
    next.onIncrease!();
    expect(moves, isEmpty);
  });

  testWidgets('第二次按下就激活，继续移动不把已打开的行重新排序', (t) async {
    final opened = <int>[];
    await mount(t, onActivate: opened.add);
    final point = t.getCenter(row(1));
    await t.tapAt(point, kind: .mouse);
    await t.pump(const .new(milliseconds: 70));
    expect(selected, {1});
    expect(opened, isEmpty);
    final second = await t.startGesture(point, kind: .mouse);
    expect(opened, [1]);
    await second.moveTo(t.getCenter(row(3)));
    await second.up();
    await t.pump();
    expect(opened, [1]);
    expect(moves, isEmpty);
    expect(selected, {1});
  });

  testWidgets('拖动以行中点区分前后，释放时提交一次最终下标，与方向键和辅助操作共享当前行', (t) async {
    await mount(t);
    final g = await drag(t, 1, t.getBottomLeft(row(3)) + const Offset(70, -2));
    expect(selected, {1});
    expect(moves, isEmpty);
    await g.up();
    await t.pumpAndSettle();
    expect(moves, [(1, 3)]);
    expect(order.take(5), [0, 2, 3, 1, 4]);
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(.arrowUp);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
    expect(moves.last, (1, 2));
    final prop = t.widget<Div>(row(1)).semantics!.properties;
    expect(prop.value, '第 3 项，共 15 项');
    prop.onDecrease!();
    await t.pumpAndSettle();
    expect(moves.last, (1, 1));
    expect(order.take(5), [0, 1, 2, 3, 4]);
    expect(t.widget<Div>(row(4)).semantics!.properties.onDecrease, isNull);
    final up = await drag(t, 3, t.getTopLeft(row(0)) + const Offset(80, 3));
    await up.up();
    await t.pumpAndSettle();
    expect(moves.last, (3, 0));
    expect(t.widget<Div>(row(3)).selected, isTrue);
  });

  testWidgets('不抢单击，轻微晃动、禁用行、移出释放、Esc、源消失和临时锁定均取消', (t) async {
    await mount(t);
    final target = t.getCenter(row(3));
    final tap = await drag(t, 2, t.getCenter(row(2)) + const Offset(2, 1));
    await tap.up();
    await t.pumpAndSettle();
    expect(selected, {2});
    for (var mode = 0; mode < 6; mode++) {
      final g = await drag(t, mode == 0 ? 4 : 1, target);
      switch (mode) {
        case 1:
          await g.moveBy(const .new(600, 0));
        case 2:
          await t.sendKeyEvent(.escape);
        case 3:
          await g.cancel();
        case 4:
          update(() => locked = true);
        case 5:
          update(() => order.remove(1));
      }
      await t.pump();
      if (mode != 3) await g.up();
      await t.pumpAndSettle();
      expect(moves, isEmpty, reason: '取消路径 $mode');
      if (mode == 4) {
        await t.tap(row(2));
        await t.pumpAndSettle();
        expect(selected, {2});
        update(() => locked = false);
        await t.pumpAndSettle();
      }
    }
  });

  testWidgets('插入线在五档缩放下只占两个实像素，移动同一插槽不遍历或重建虚拟候选', (t) async {
    addTearDown(t.view.reset);
    for (final scale in [1.0, 1.25, 1.5, 1.75, 2.0]) {
      t.view.devicePixelRatio = scale;
      t.view.physicalSize = const Size(600, 400) * scale;
      final boundary = GlobalKey();
      var reads = 0;
      final source = WinListSource<int>(
        itemCount: 1000000,
        itemAt: (i) {
          reads++;
          return .new(value: i, label: '文件$i');
        },
        indexOfValue: (v) => v,
      );
      await t.pumpWidget(
        WinStage.build(
          RepaintBoundary(
            key: boundary,
            child: SizedBox(
              height: 180,
              child: WinDragListBox<int>(
                options: source,
                selected: const {0},
                rowHeight: 24,
                onChanged: (_) {},
                onReorder: (_, _) {},
              ),
            ),
          ),
          width: 300,
        ),
      );
      await t.pumpAndSettle();
      final point = t.getTopLeft(row(3)) + const Offset(80, 3);
      final g = await drag(t, 0, point);
      await t.pumpAndSettle();
      final initial = reads;
      for (var i = 0; i < 12; i++) {
        await g.moveTo(point + Offset(i.toDouble(), 1));
        await t.pump();
      }
      expect(reads, initial);
      expect(initial, lessThan(250));
      final pixels = await Pixels.read(t, boundary);
      final x = (180 * scale).round();
      final y = ((t.getTopLeft(row(3)).dy - t.getTopLeft(find.byKey(boundary)).dy) * scale).round();
      final hits = <int>[];
      for (var j = y - 4; j <= y + 4; j++) {
        if (pixels.rgba.getUint32(4 * (j * pixels.width + x)) == 0x0078d4ff) hits.add(j);
      }
      expect(hits, hasLength(2), reason: 'DPR $scale: $hits');
      expect(hits.last - hits.first, 1);
      await g.cancel();
      await t.pumpAndSettle();
    }
  });

  testWidgets('边缘自动滚动越过源行回收区，松手和卸载都结束逐帧工作', (t) async {
    await mount(t, length: 180);
    final viewport = t.getRect(find.byType(WinDragListBox<int>));
    final g = await drag(t, 1, viewport.bottomCenter - const Offset(0, 3));
    for (var i = 0; i < 25; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    expect(row(1).hitTestable(), findsNothing);
    await g.up();
    await t.pumpAndSettle();
    expect(moves.single.$1, 1);
    expect(moves.single.$2, greaterThan(8));
    expect(row(1).hitTestable(), findsOne);
    final next = await drag(t, 1, viewport.topCenter + const Offset(0, 3));
    await t.pump(const Duration(milliseconds: 40));
    await t.pumpWidget(const SizedBox.shrink());
    await next.up();
    await t.pumpAndSettle();
    expect(moves, hasLength(1));
    expect(t.takeException(), isNull);
  });
}
