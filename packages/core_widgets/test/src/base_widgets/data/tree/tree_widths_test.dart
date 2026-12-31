import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/base_widgets/data/tree/width.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

/// 记录按业务键回查节点的次数，避免把主机负载当作性能回归。
class _Visit {
  _Visit(this.id, this.onLookup);
  final int id;
  final VoidCallback onLookup;

  @override
  int get hashCode {
    onLookup();
    return id;
  }

  @override
  bool operator ==(Object other) => identical(this, other);
}

void main() {
  test('单目录开合不再逐项查询一万个业务键，旧投影和隐藏分支展开状态不变', () {
    var reads = 0;
    final keys = List.generate(10000, (i) => _Visit(i, () => reads++));
    final data = TreeController(
      items: [
        for (var i = 0; i < keys.length; i += 100)
          TreeItem(
            value: keys[i],
            children: [
              TreeItem(
                value: keys[i + 1],
                children: [TreeItem(value: keys[i + 2])],
              ),
              for (var j = 3; j < 100; j++) TreeItem(value: keys[i + j]),
            ],
          ),
      ],
    )..expandAll();
    addTearDown(data.dispose);
    final before = data.visibleNodes;
    expect(before.length, 10000);
    reads = 0;
    data.collapse(keys[0]);
    final collapsed = data.visibleNodes;
    expect(collapsed.length, 9901);
    expect(data.visibleIndexOf(keys[1]), isNull);
    expect(data.visibleIndexOf(keys[9999]), 9900);
    expect(reads, lessThan(50));
    data.collapse(keys[1]);
    expect(data.visibleNodes, same(collapsed));
    data.expand(keys[0]);
    expect(data.visibleNodes.length, 9999);
    expect(data.visibleIndexOf(keys[2]), isNull);
    expect(data.visibleIndexOf(keys[9999]), 9998);
    data.expand(keys[1]);
    expect(data.visibleNodes.length, 10000);
    expect(data.visibleIndexOf(keys[2]), 2);
    expect(data.visibleIndexOf(keys[9999]), 9999);
    expect(reads, lessThan(350));
    expect(before[2].node.value, same(keys[2]));
    expect(collapsed[1].node.value, same(keys[100]));
    // 两次操作间没有读取投影，不能把第一次的增量套到第二次之后。
    data.collapse(keys[5000]);
    data.collapse(keys[9900]);
    expect(data.visibleNodes.length, 9802);
    expect(data.visibleIndexOf(keys[9900]), 9801);
    expect(data.visibleIndexOf(keys[5001]), isNull);
    expect(data.visibleIndexOf(keys[9999]), isNull);
  });

  test('分支边界跨过整页和残页时，已测槽位、零宽和峰值随投影同步平移', () {
    for (final start in [1, 63, 64, 65, 128]) {
      for (final count in [1, 63, 64, 65, 129]) {
        final widths = TreeWidths();
        final expected = <int, double>{};
        for (final i in [0, 37, 63, 64, 77, 127, 128, 129, 160, 230, 300]) {
          final w = i == start ? 999.0 : i.toDouble();
          widths.report(i, w, w);
          if (i < start || i >= start + count) expected[i] = w;
        }
        int? unexpected(int i) => throw StateError('单次开合不应按键回查 $i');
        widths.remap(unexpected, shift: (start: start, delta: -count));
        expect(widths.contentWidth(0), 300);
        widths.remap(unexpected, shift: (start: start, delta: count));
        final seen = <int>[];
        widths.remap((i) {
          seen.add(i);
          return i;
        });
        expect(seen, unorderedEquals(expected.keys));
        for (final i in expected.keys.toList().reversed) {
          expect(widths.contentWidth(0), expected[i]);
          widths.report(i, 0, 0);
        }
        widths.dispose();
      }
    }
  });

  test('稀疏测宽只分配到访页，缩短并列峰值和迁移后的峰值仍准确', () {
    final widths = TreeWidths();
    addTearDown(widths.dispose);
    var changes = 0;
    widths.addListener(() => changes++);
    widths.report(0, 512, 100);
    widths.report(63, 512, 110);
    widths.report(99999, 512, 112);
    widths.report(99998, 360, 90);
    expect(widths.debugStorageBytes, 2048);
    widths.report(63, 340, 100);
    widths.report(0, 260, 100);
    expect(changes, 1);
    widths.report(99999, 220, 112);
    expect(widths.contentWidth(240), 360);
    expect(changes, 2);
    final seen = <int>{};
    widths.remap((index) {
      seen.add(index);
      return index < 64 ? 63 - index : null;
    });
    expect(seen, {0, 63, 99998, 99999});
    expect(widths.contentWidth(240), 340);
    expect(widths.debugStorageBytes, 1024);
    widths.report(0, 0, 0);
    expect(widths.contentWidth(240), 260);
    widths.remap((index) => index == 0 ? 810 : null);
    expect(widths.contentWidth(240), 240);
    widths.clear();
    expect(widths.debugStorageBytes, 0);
  });

  test('万次不同宽度不按文字或访问次数扩张，回访和折叠后只保留当前投影', () {
    final widths = TreeWidths();
    addTearDown(widths.dispose);
    for (var i = 0; i < 10000; i++) {
      widths.report(i, 64 + i / 10, 48);
    }
    for (var i = 9999; i >= 0; i--) {
      widths.report(i, 64 + i / 10, 58);
    }
    expect(widths.debugStorageBytes, 157 * 1024);
    expect(widths.contentWidth(320), closeTo(1063.9, .001));
    widths.remap((index) => index % 100 == 0 ? index ~/ 100 : null);
    expect(widths.debugStorageBytes, 2048);
    expect(widths.contentWidth(320), 1054);
  });

  testWidgets('万行跨段往返及首尾跳转不为途经节点构建或测量，折叠后沿用正确的离屏宽度', (tester) async {
    final data = TreeController(
      items: [
        for (var i = 0; i < 10000; i += 100)
          TreeItem(
            value: i,
            children: [for (var j = 1; j < 100; j++) TreeItem(value: i + j)],
          ),
      ],
    )..expandAll();
    addTearDown(data.dispose);
    final built = <int>[];
    final measured = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: TestFrame(
          child: TestBox(
            width: 240,
            height: 160,
            child: Tree(
              controller: data,
              builder: (_, node) {
                final id = node.value as int;
                built.add(id);
                return LayoutBuilder(
                  builder: (_, _) {
                    measured.add(id);
                    return SizedBox(
                      width: id == 9999
                          ? 700
                          : id == 5291
                          ? 600
                          : 50,
                      height: 20,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
    final widths = tester.widgetList<TreeRow>(find.byType(TreeRow)).first.widths;
    final targets = [1202, 5290, 8150, 3001, 9786, 133, 7532, 9995];
    for (final top in [...targets, ...targets.reversed, 0]) {
      built.clear();
      measured.clear();
      data.scrollState!.jumpTo(top * 32);
      await tester.pump();
      expect(find.byKey(ValueKey<Object>(top)), findsOneWidget);
      expect(built.length, lessThanOrEqualTo(9));
      expect(measured.length, lessThanOrEqualTo(9));
      expect([...built, ...measured], everyElement(inInclusiveRange(top - 2, top + 6)));
    }
    expect(widths.debugStorageBytes, lessThanOrEqualTo(18 * 1024));
    final scroll = data.scrollState!;
    expect(scroll.dimensionsOf(.horizontal)!.max, 528);
    await scroll.scrollTo(x: 500);
    data.collapse(0);
    // 监听者提前读取了中间投影，视图跳过它时不能只使用第二次折叠的增量。
    expect(data.visibleNodes.length, 9901);
    data.collapse(9900);
    await tester.pumpAndSettle();
    expect(scroll.dimensionsOf(.horizontal)!.max, 428);
    expect(scroll.offset2D.dx, 428);
    data.collapse(5200);
    await tester.pumpAndSettle();
    expect(scroll.dimensionsOf(.horizontal)!.max, 0);
    expect(scroll.offset2D.dx, 0);
  });
}
