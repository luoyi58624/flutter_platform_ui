import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder grip(int id) => find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '移动工具$id');
  Finder band(int id) => find.byKey(ValueKey(id));
  WinRebarBand<int> strip(int id) => .new(
    value: id,
    label: '工具$id',
    width: 100.5,
    child: SizedBox(
      height: 32,
      child: StatefulBuilder(key: ValueKey('content-$id'), builder: (_, _) => const SizedBox.expand()),
    ),
  );

  testWidgets('工具带逐组换行并填满整行，重排、锁定和调整宽度保留内部状态', (t) async {
    Widget host(double width, List<int> order, {bool locked = false}) => WinStage.build(
      WinRebar<int>(bands: order.map(strip).toList(), onReorder: locked ? null : (_, _) {}),
      width: width,
    );
    await t.pumpWidget(host(253, [1, 2, 3]));
    final state = t.state(find.byKey(const ValueKey('content-2')));
    expect(t.getSize(band(1)).width, 100.5);
    expect(t.getSize(band(2)).width, 152.5);
    expect(t.getSize(band(3)).width, 253);
    expect(t.getRect(band(3)).top, t.getRect(band(1)).bottom);
    await t.pumpWidget(host(91, [3, 1, 2], locked: true));
    expect(grip(2), findsNothing);
    expect(t.getSize(band(2)).width, 91);
    expect(t.state(find.byKey(const ValueKey('content-2'))), same(state));
    await t.pumpWidget(host(332, [2, 3, 1]));
    expect(t.getRect(band(2)).top, t.getRect(band(1)).top);
    expect(t.state(find.byKey(const ValueKey('content-2'))), same(state));
    expect(t.takeException(), isNull);
  });

  testWidgets('手柄跟随分区真实高度，在高分区的下缘也能拖放', (t) async {
    final moved = <int>[];
    await t.pumpWidget(
      WinStage.build(
        WinRebar<int>(
          bands: [
            const .new(value: 1, label: '工具1', width: 100, child: SizedBox(height: 60)),
            strip(2),
          ],
          onReorder: (value, _) => moved.add(value),
        ),
      ),
    );
    final edge = t.getRect(band(1)).bottomLeft + const Offset(5, -3);
    expect(t.getRect(grip(1)).contains(edge), isTrue);
    final pointer = await t.startGesture(edge, kind: .mouse);
    await pointer.moveBy(const .new(7, 0));
    await t.pump();
    await pointer.moveTo(t.getCenter(band(2)));
    await t.pump();
    await pointer.up();
    await t.pumpAndSettle();
    expect(moved, [1]);
  });

  testWidgets('拖动手柄跨行交换；小幅晃动、异栏同名分区和锁定不提交', (t) async {
    final changes = <(int, int)>[];
    var locked = false;
    late StateSetter update;
    final order = [1, 2, 3];
    await t.pumpWidget(
      WinStage.build(
        Column(
          mainAxisSize: .min,
          children: [
            StatefulBuilder(
              builder: (context, set) {
                update = set;
                return WinRebar<int>(
                  bands: order.map(strip).toList(),
                  onReorder: locked
                      ? null
                      : (id, index) => set(() {
                          changes.add((id, index));
                          order.remove(id);
                          order.insert(index, id);
                        }),
                );
              },
            ),
            WinRebar<int>(bands: [strip(1), strip(2)], onReorder: (id, index) => changes.add((id, index))),
          ],
        ),
        width: 226,
      ),
    );
    final source = grip(1).first;
    final point = t.getCenter(source);
    final pointer = await t.startGesture(point, kind: .mouse);
    await pointer.moveBy(const .new(2, 1));
    await pointer.up();
    await t.pumpAndSettle();
    expect(changes, isEmpty);
    Future<void> move(Finder target, {bool lock = false}) async {
      final drag = await t.startGesture(t.getCenter(source), kind: .mouse);
      await drag.moveBy(const .new(7, 0));
      await t.pump();
      await drag.moveTo(t.getCenter(target));
      await t.pump();
      if (lock) {
        update(() => locked = true);
        await t.pump();
      }
      await drag.up();
      await t.pumpAndSettle();
    }

    await move(band(2).last);
    expect(changes, isEmpty);
    await move(band(3));
    expect(changes, [(1, 2)]);
    expect(order, [2, 3, 1]);
    await move(band(2).first, lock: true);
    expect(changes, [(1, 2)]);
    expect(t.takeException(), isNull);
  });

  testWidgets('手柄键盘支持 RTL、首尾和读屏按序移动，不进入分区内命令', (t) async {
    final order = [1, 2, 3];
    final before = FocusNode();
    addTearDown(before.dispose);
    await t.pumpWidget(
      WinStage.build(
        Column(
          mainAxisSize: .min,
          children: [
            WinCommandButton(focusNode: before, onPressed: () {}, child: '前一个'),
            StatefulBuilder(
              builder: (_, set) => WinRebar<int>(
                bands: order.map(strip).toList(),
                onReorder: (id, i) => set(() {
                  order.remove(id);
                  order.insert(i, id);
                }),
              ),
            ),
          ],
        ),
        width: 340,
        rtl: true,
      ),
    );
    before.requestFocus();
    await t.pumpAndSettle();
    Future<void> key(LogicalKeyboardKey key) async {
      await t.sendKeyEvent(key);
      await t.pumpAndSettle();
    }

    await key(.tab);
    await key(.arrowLeft);
    expect(order, [2, 1, 3]);
    await key(.end);
    expect(order, [2, 3, 1]);
    await key(.home);
    expect(order, [1, 2, 3]);
    final semantics = t.widget<Div>(grip(1)).semantics!.properties;
    expect(semantics.onDecrease, isNull);
    semantics.onIncrease!();
    await t.pumpAndSettle();
    expect(order, [2, 1, 3]);
  });
}
