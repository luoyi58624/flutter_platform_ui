import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show VirtualViewport;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GlobalKey<ScrollState> driver;
  setUp(() => driver = GlobalKey<ScrollState>());
  Widget host(Widget body) => Directionality(textDirection: .ltr, child: body);
  Widget list(int count) => VirtualList.builder(
    key: const ValueKey('list'),
    itemCount: count,
    itemExtent: 40,
    itemBuilder: (_, i) => SizedBox(key: ValueKey(i), height: 40),
  );

  testWidgets('V6 上一帧 100 + 同帧滚轮 12 + 头部变高 20，只补一次', (tester) async {
    final height = ValueNotifier(80.0);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      host(
        Scroll(
          key: driver,
          children: [
            ValueListenableBuilder(
              valueListenable: height,
              builder: (_, h, _) => SizedBox(height: h),
            ),
            list(50),
          ],
        ),
      ),
    );
    driver.currentState!.jumpTo(100);
    await tester.pump();
    final row = find.byKey(const ValueKey(1));
    expect(tester.getTopLeft(row).dy, 20);
    // 通过真实滚轮写入 12 像素，不发起会让阅读锚点失效的跳转命令。
    await tester.sendEventToBinding(
      PointerScrollEvent(position: tester.getCenter(find.byKey(driver)), scrollDelta: const .new(0, 12)),
    );
    expect(driver.currentState!.offset, 112);
    height.value = 100;
    await tester.pump();
    expect(driver.currentState!.offset, 132);
    expect(tester.getTopLeft(row).dy, 8);
    height.value = 60;
    await tester.pump();
    expect(driver.currentState!.offset, 92);
    expect(tester.getTopLeft(row).dy, 8);
    driver.currentState!.jumpTo(400);
    height.value = 80;
    await tester.pump();
    expect(driver.currentState!.offset, 400);
  });

  for (final reverse in [false, true]) {
    testWidgets('V6 段前增加 20 保持阅读位置，起点仍为零 reverse=$reverse', (tester) async {
      Widget tree(double height) => host(
        Scroll(
          key: driver,

          reverse: reverse,
          children: [
            SizedBox(height: height),
            list(50),
          ],
        ),
      );
      await tester.pumpWidget(tree(800));
      driver.currentState!.jumpTo(820);
      await tester.pump();
      final row = find.byKey(const ValueKey(1));
      final original = tester.getTopLeft(row);
      await tester.pumpWidget(tree(820));
      expect(driver.currentState!.offset, 840);
      expect(tester.getTopLeft(row), original);
      expect(driver.currentState!.minScrollExtent, 0);
      driver.currentState!.jumpTo(-120);
      await tester.pump();
      await tester.pumpWidget(tree(840));
      expect(driver.currentState!.offset, 0);
    });
  }

  for (final atEnd in [false, true]) {
    testWidgets('跟尾不覆盖追加同帧的明确行目标，原贴尾=$atEnd', (tester) async {
      Widget page(int count) => host(
        Center(
          child: SizedBox(
            height: 200,
            child: Scroll(key: driver, pinToEnd: true, children: [list(count)]),
          ),
        ),
      );
      await tester.pumpWidget(page(100));
      final scroll = driver.currentState!;
      if (atEnd) {
        scroll.jumpTo(3800);
        await tester.pump();
      }
      final pending = scroll.jumpToIndex(95);
      scroll.notifyItemsInserted(100, 20);
      await tester.pumpWidget(page(120));
      expect(await pending, isTrue);
      expect((scroll.offset, scroll.maxScrollExtent), (3800, 4600));
    });
  }

  for (final remaining in [0.0, 20.0]) {
    testWidgets('头部增高前决定是否跟尾，保留原距尾 $remaining', (tester) async {
      Widget page(double height) => host(
        Scroll(
          key: driver,
          pinToEnd: true,
          children: [
            SizedBox(height: height),
            list(100),
          ],
        ),
      );
      await tester.pumpWidget(page(40));
      final scroll = driver.currentState!;
      scroll.jumpTo(scroll.maxScrollExtent - remaining);
      await tester.pump();
      await tester.pumpWidget(page(100));
      expect(scroll.extentAfter, remaining);
    });
  }

  testWidgets('V6 贴尾跟随；不贴尾保留阅读位置', (tester) async {
    Widget page(int count) => host(Scroll(key: driver, pinToEnd: true, children: [list(count)]));
    await tester.pumpWidget(page(50));
    driver.currentState!.jumpTo(1400);
    await tester.pump();
    await tester.pumpWidget(page(60));
    expect(driver.currentState!.offset, 1800);
    driver.currentState!.jumpTo(350);
    await tester.pump();
    await tester.pumpWidget(page(70));
    expect(driver.currentState!.offset, 350);
  });

  testWidgets('V7 普通与混排互换保持根、业务 Key，并跟随段前插入和移除', (tester) async {
    final key = GlobalKey();
    final article = SizedBox(key: key, height: 1000);
    final heading = const SizedBox(height: 100);
    await tester.pumpWidget(host(Scroll(key: driver, children: [heading, article])));
    final element = key.currentContext;
    final root = tester.renderObject(find.byType(VirtualViewport));
    driver.currentState!.jumpTo(150);
    await tester.pump();
    await tester.pumpWidget(host(Scroll(key: driver, children: [heading, list(2), article])));
    expect(tester.renderObject(find.byType(VirtualViewport)), same(root));
    expect(key.currentContext, same(element));
    expect(driver.currentState!.offset, 230);
    expect(tester.getTopLeft(find.byKey(key)).dy, -50);
    await tester.pumpWidget(host(Scroll(key: driver, children: [heading, article])));
    expect(tester.renderObject(find.byType(VirtualViewport)), same(root));
    expect(driver.currentState!.offset, 150);
  });

  testWidgets('V7 普通、separated 和嵌套 padding 语义按业务计数，更新前缀不重建后段', (tester) async {
    var builds = 0;
    Widget row(String label) => Div(
      semantics: .new(container: true, label: label),
      style: .new(height: 35),
    );
    final last = VirtualList.builder(
      padding: const .all(4),
      itemCount: 2,
      itemExtent: 35,
      itemBuilder: (_, i) {
        builds++;
        return row('last $i');
      },
    );
    Widget page(int count) => host(
      Scroll(
        key: driver,
        children: [
          row('head'),
          VirtualList.separated(
            itemCount: count,
            itemBuilder: (_, i) => row('middle $i'),
            separatorBuilder: (_, _) => const SizedBox(height: 2),
          ),
          last,
        ],
      ),
    );
    for (final count in [3, 2]) {
      await tester.pumpWidget(page(count));
      final map = <String, int?>{};
      int? total;
      void collect(SemanticsNode node) {
        if (node.label.isNotEmpty) {
          SemanticsNode? owner = node;
          while (owner != null && owner.indexInParent == null) {
            owner = owner.parent;
          }
          map[node.label] = owner?.indexInParent;
        }
        total ??= node.getSemanticsData().scrollChildCount;
        node.visitChildren((child) {
          collect(child);
          return true;
        });
      }

      collect(tester.binding.renderViews.single.debugSemantics!);
      expect(total, count + 3);
      expect(map, {
        'head': 0,
        for (var i = 0; i < count; i++) 'middle $i': i + 1,
        'last 0': count + 1,
        'last 1': count + 2,
      });
      expect(builds, 2);
    }
  });
}
