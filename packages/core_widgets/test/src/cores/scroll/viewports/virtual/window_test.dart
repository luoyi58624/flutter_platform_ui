import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState, VirtualList, VirtualGrid, VirtualMasonry;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final inputs = [
    for (final reverse in [false, true])
      for (final kind in <PointerDeviceKind>[.touch, .trackpad]) (reverse, kind),
  ];
  for (final (reverse, kind) in inputs) {
    testWidgets('${kind.name} 快速换向时两端都有内容，行位置和像素偏移一致 reverse=$reverse', (tester) async {
      final driver = GlobalKey<ScrollState>();
      final builds = <int, int>{};
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: 320,
              height: 200,
              child: Scroll(
                initialPixels: 8000,
                key: driver,
                physics: .clamp,
                reverse: reverse,
                children: [
                  VirtualList.builder(
                    scrollCacheExtent: const .pixels(100),
                    itemCount: 1000000,
                    itemExtent: 40,
                    itemBuilder: (context, i) {
                      builds[i] = (builds[i] ?? 0) + 1;
                      return Div(
                        key: ValueKey(i),
                        event: .new(onTap: (_) {}),
                        child: '$i',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(Scroll));
      final drag = await tester.startGesture(box.center, kind: kind);
      for (final dy in [-24, -7, -61, -95, 38, 59, -362, -55, 548, 84, 20, -48, 48, -12, 12]) {
        await drag.moveBy(.new(0, dy.toDouble()));
        await tester.pump(const .new(milliseconds: 16));
        for (final y in [.5, 79.5, 151.5, 199.5]) {
          final point = box.topLeft + Offset(160, y);
          final row = ((driver.currentState!.offset + (reverse ? 200 - y : y)) / 40).floor();
          final item = find.byKey(ValueKey(row));
          final rect = tester.getRect(item);
          expect(rect.contains(point), isTrue, reason: '$row @ $point, offset=${driver.currentState!.offset}');
          final path = tester.hitTestOnBinding(point).path;
          final target = tester.renderObject(item);
          expect(path.any((e) => e.target == target), kind == .trackpad, reason: '$row @ $point');
        }
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(builds.length, lessThan(70));
    });
  }

  testWidgets('变高项已经填满窗口时，不提前创建下一项再丢弃', (tester) async {
    final driver = GlobalKey<ScrollState>();
    final builds = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: SizedBox(
            width: 280,
            height: 100,
            child: Scroll(
              key: driver,
              children: [
                VirtualList.builder(
                  scrollCacheExtent: const .pixels(0),
                  itemCount: 1000,
                  itemBuilder: (_, i) {
                    builds.add(i);
                    return SizedBox(height: i == 5 ? 60 : 20);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(builds, [0, 1, 2, 3, 4]);
    driver.currentState!.jumpTo(40);
    await tester.pump();
    expect(builds, [0, 1, 2, 3, 4, 5]);
    driver.currentState!.jumpTo(70);
    await tester.pump();
    expect(builds, [0, 1, 2, 3, 4, 5, 6]);
  });

  testWidgets('十亿行的首次挂载、远跳和重新配置只读取缓存窗口里的类型', (tester) async {
    var reads = 0;
    const count = 1000000000;
    final driver = GlobalKey<ScrollState>();
    Widget build() => Directionality(
      textDirection: .ltr,
      child: Scroll(
        key: driver,
        children: [
          VirtualList.recycler(
            itemCount: count,
            itemExtent: 40,
            itemType: (i) {
              reads++;
              return i % 2;
            },
            itemBuilder: (context, index) =>
                ValueListenableBuilder(valueListenable: index, builder: (_, i, _) => Text('行 $i')),
          ),
        ],
      ),
    );
    await tester.pumpWidget(build());
    expect(reads, inInclusiveRange(1, 40));
    driver.currentState!.jumpTo(driver.currentState!.maxScrollExtent);
    await tester.pump();
    expect(find.text('行 999999999'), findsOneWidget);
    await tester.pumpWidget(build());
    expect(reads, lessThan(130));
  });

  for (final (reverse, kind) in inputs) {
    testWidgets('${kind.name} 混排色块、列表、网格和瀑布流换向，缓存命中和穿透时均无空白 reverse=$reverse', (tester) async {
      final driver = GlobalKey<ScrollState>();
      Widget tile(double extent) => SizedBox(
        height: extent,
        child: const ColoredBox(color: .new(0xff26a69a)),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: 300,
              height: 220,
              child: Scroll(
                key: driver,
                reverse: reverse,
                physics: .clamp,
                children: [
                  tile(16),
                  VirtualList.builder(
                    scrollCacheExtent: const .pixels(160),
                    itemCount: 15,
                    itemBuilder: (_, i) => tile(i.isEven ? 54 : 32),
                  ),
                  tile(28),
                  VirtualGrid.builder(
                    scrollCacheExtent: const .pixels(160),
                    crossAxisCount: 2,
                    mainAxisExtent: 44,
                    itemCount: 24,
                    itemBuilder: (_, i) => tile(44),
                  ),
                  VirtualMasonry.builder(
                    scrollCacheExtent: const .pixels(160),
                    crossAxisCount: 2,
                    itemCount: 500,
                    itemBuilder: (_, i) => tile(31 + 17.0 * (i % 4)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byType(Scroll));
      final drag = await tester.startGesture(rect.center, kind: kind);
      final steps = [
        36,
        11,
        52,
        154,
        89,
        71,
        124,
        133,
        145,
        42,
        71,
        158,
        183,
        47,
        134,
        260,
        192,
        190,
        74,
        21,
        51,
        47,
        72,
        50,
      ];
      for (final distance in [...steps, ...steps.reversed.map((d) => -d)]) {
        await drag.moveBy(.new(0, (reverse ? distance : -distance).toDouble()));
        await tester.pump(const .new(milliseconds: 16));
        // 拖动时手指不能点到色块，是否填满窗口要独立核对实际几何。
        final boxes = {
          for (final box in tester.renderObjectList<RenderBox>(find.byType(ColoredBox)))
            box: box.localToGlobal(.zero) & box.size,
        };
        for (final x in [36.25, 260.25]) {
          for (final y in [.25, 76.25, 138.25, 219.75]) {
            final point = rect.topLeft + Offset(x, y);
            final visible = boxes.entries.where((e) => e.value.contains(point));
            expect(visible.length, 1, reason: 'offset=${driver.currentState!.offset}, point=$point');
            final hits = tester.hitTestOnBinding(point).path.map((e) => e.target).where(boxes.containsKey);
            expect(hits, kind == .touch ? isEmpty : equals([visible.single.key]));
          }
        }
      }
      await drag.up();
      await tester.pumpAndSettle();
    });
  }
}
