import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show VirtualViewport;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GlobalKey<ScrollState> driver;
  setUp(() => driver = GlobalKey<ScrollState>());

  Widget host(
    List<Widget> items, {
    double spacing = 0,
    EdgeInsets padding = .zero,
    bool reverse = false,
    bool refresh = false,
  }) => Directionality(
    textDirection: .ltr,
    child: Scroll(
      reverse: reverse,
      key: driver,
      scrollbar: const NoScrollbar(),
      onRefresh: refresh ? () async {} : null,
      spacing: spacing,
      padding: padding,
      children: items,
    ),
  );

  testWidgets('V2 直接成员间距与段内行高各自计一次', (tester) async {
    final tail = GlobalKey();
    await tester.pumpWidget(
      host([
        const SizedBox(height: 100),
        VirtualList.builder(
          scrollCacheExtent: const .pixels(0),
          itemCount: 200,
          itemExtent: 40,
          itemBuilder: (_, i) => SizedBox(key: ValueKey(i)),
        ),
        SizedBox(key: tail, height: 80),
      ], spacing: 20),
    );
    expect(driver.currentState!.maxScrollExtent, 7620);
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dy, 120);
    expect(tail.currentContext, isNotNull);
    driver.currentState!.jumpTo(7620);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(tail)).dy, 520);
  });

  testWidgets('空段折叠，零高普通项、嵌套 padding、网格保留自己的间距', (tester) async {
    Widget empty([EdgeInsetsGeometry padding = .zero]) => VirtualList.builder(
      padding: padding,
      scrollCacheExtent: const .pixels(0),
      itemCount: 0,
      itemBuilder: (_, _) => throw StateError('empty'),
    );
    final last = GlobalKey();
    await tester.pumpWidget(
      host(
        [
          empty(),
          const SizedBox(height: 20),
          const SizedBox.shrink(),
          empty(),
          empty(const EdgeInsets.all(2) + const EdgeInsets.all(3)),
          VirtualGrid.builder(
            scrollCacheExtent: const .pixels(0),
            crossAxisCount: 2,
            itemCount: 2,
            itemBuilder: (_, _) => const SizedBox(height: 60),
          ),
          SizedBox(key: last, height: 100),
          empty(),
        ],
        spacing: 6,
        padding: const .fromLTRB(10, 11, 15, 13),
      ),
    );
    expect(tester.getTopLeft(find.byKey(last)), const Offset(10, 125));
    expect(tester.getSize(find.byKey(last)).width, 775);
    await tester.pumpWidget(host([]));
    expect(driver.currentState!.maxScrollExtent, 0);
  });

  testWidgets('有键槽位穿过刷新末槽切换；普通项重绘隔离，虚拟段不强加边界', (tester) async {
    final key = GlobalKey();
    final first = SizedBox(key: key, height: 50);
    final list = VirtualList.builder(
      scrollCacheExtent: const .pixels(0),
      key: const ValueKey('list'),
      itemCount: 3,
      itemExtent: 40,
      itemBuilder: (_, _) => const SizedBox(),
    );
    await tester.pumpWidget(host([first, list]));
    final saved = key.currentContext;
    final root = tester.renderObject<RenderBox>(find.byType(VirtualViewport));
    final children = <RenderObject>[];
    root.visitChildren(children.add);
    expect(children.map((c) => c.isRepaintBoundary), [true, false]);
    await tester.pumpWidget(host([list, first], refresh: true));
    expect(key.currentContext, same(saved));
    expect(tester.getTopLeft(find.byKey(key)).dy, 120);
    await tester.pumpWidget(host([first, list], reverse: true, padding: const .only(bottom: 15)));
    expect(key.currentContext, same(saved));
    expect(tester.getTopLeft(find.byKey(key)).dy, 535);
  });

  for (final reverse in [false, true]) {
    for (final padded in [false, true]) {
      testWidgets('前段同帧增高，行跳转首帧按最终起点对齐且只发布一次 reverse=$reverse padded=$padded', (tester) async {
        Widget page(double extra) => host([
          if (padded)
            VirtualList(
              padding: .only(bottom: extra),
              children: const [SizedBox(height: 40)],
            )
          else
            SizedBox(height: 40 + extra),
          VirtualList.builder(itemCount: 100, itemExtent: 40, itemBuilder: (_, i) => SizedBox(key: ValueKey(i))),
        ], reverse: reverse);
        await tester.pumpWidget(page(0));
        final scroll = driver.currentState!;
        final values = <double>[];
        scroll.offsetListenable.addListener(() => values.add(scroll.offset));
        final pending = scroll.jumpToIndex(10);
        await tester.pumpWidget(page(60));
        expect(scroll.offset, 500);
        final row = tester.getRect(find.byKey(const ValueKey(10)));
        final viewport = tester.getRect(find.byKey(driver));
        expect(reverse ? row.bottom : row.top, reverse ? viewport.bottom : viewport.top);
        expect(await pending, isTrue);
        expect(values, [500]);
      });
    }
  }

  for (final (index, alignment, start, target) in [
    (10, 0.0, 440.0, 500.0),
    (10, .5, 120.0, 220.0),
    (12, 1.0, 0.0, 20.0),
    (99, 0.0, 0.0, 3500.0),
  ]) {
    testWidgets('前缀变化后再计算对齐与夹断 index=$index alignment=$alignment start=$start', (tester) async {
      Widget page(double height) => host([
        SizedBox(height: height),
        VirtualList.builder(itemCount: 100, itemExtent: 40, itemBuilder: (_, i) => SizedBox(key: ValueKey(i))),
      ]);
      await tester.pumpWidget(page(40));
      final scroll = driver.currentState!;
      if (start != 0) {
        scroll.jumpTo(start);
        await tester.pump();
      }
      final values = <double>[];
      scroll.offsetListenable.addListener(() => values.add(scroll.offset));
      final pending = scroll.jumpToIndex(index, alignment: alignment);
      await tester.pumpWidget(page(100));
      expect(scroll.offset, target);
      expect(await pending, isTrue);
      expect(values, [target]);
      expect(tester.getTopLeft(find.byKey(ValueKey(index))).dy, 100 + index * 40 - target);
    });
  }

  for (final (mode, index, alignment, start, target) in [
    ('grow', 10, .5, 360.0, 420.0),
    ('shrink', 10, .5, 420.0, 360.0),
    ('header', 10, .5, 360.0, 480.0),
    ('end', 10, 1.0, 280.0, 340.0),
    ('first', 1, 1.0, 0.0, 240.0),
    ('reverse', 10, 1.0, 280.0, 340.0),
    ('clamp', 99, 0.0, 3800.0, 3900.0),
  ]) {
    testWidgets('自然行前缀重测后首帧对齐，按最终净位移发布一次：$mode', (tester) async {
      final reverse = mode == 'reverse';
      final updates = <(double, double?)>[];
      Widget page(bool next) => Center(
        child: SizedBox(
          width: 300,
          height: 200,
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) {
              if (n.depth == 0) updates.add((n.metrics.pixels, n.scrollDelta));
              return false;
            },
            child: host([
              SizedBox(
                height: mode == 'first'
                    ? 300
                    : mode == 'header' && next
                    ? 100
                    : 40,
              ),
              VirtualList.builder(
                itemCount: 100,
                itemBuilder: (_, i) =>
                    SizedBox(key: ValueKey(i), height: i == index - 1 && next != (mode == 'shrink') ? 100 : 40),
              ),
            ], reverse: reverse),
          ),
        ),
      );
      await tester.pumpWidget(page(false));
      final scroll = driver.currentState!;
      if (start > 0) {
        scroll.jumpTo(start);
        await tester.pump();
      }
      updates.clear();
      final values = <double>[];
      scroll.offsetListenable.addListener(() => values.add(scroll.offset));
      final pending = scroll.jumpToIndex(index, alignment: alignment);
      await tester.pumpWidget(page(true));
      final row = tester.getRect(find.byKey(ValueKey(index)));
      final viewport = tester.getRect(find.byKey(driver));
      expect(reverse ? viewport.bottom - row.bottom : row.top - viewport.top, alignment == .5 ? 80 : 160);
      expect(scroll.offset, target);
      expect(await pending, isTrue);
      expect(values, [target]);
      expect(updates, [(target, target - start)]);
    });
  }

  for (final editFirst in [false, true]) {
    testWidgets('等长换序的阅读锚不能覆盖另一段的行定位，先更新=$editFirst', (tester) async {
      const a = ValueKey('a'), b = ValueKey('b');
      var edited = false;
      Widget page() => host([
        for (final key in [a, b])
          VirtualList.builder(
            key: key,
            itemCount: 100,
            itemExtent: 40,
            scrollCacheExtent: const .pixels(0),
            padding: const .symmetric(vertical: 8),
            itemBuilder: (_, i) => SizedBox(key: ValueKey((key, key == a && edited ? i - 1 : i))),
          ),
      ], reverse: editFirst);
      await tester.pumpWidget(page());
      final scroll = driver.currentState!;
      scroll.jumpTo(200);
      await tester.pump();
      void edit() {
        edited = true;
        scroll.notifyItemsInserted(0, 1, listKey: a);
        scroll.notifyItemsRemoved(100, 1, listKey: a);
      }

      if (editFirst) edit();
      final request = scroll.jumpToIndex(10, listKey: b);
      if (!editFirst) edit();
      await tester.pumpWidget(page());
      expect(await request, isTrue);
      expect(scroll.offset, 4424);
      expect(find.byKey(const ValueKey((b, 10))), findsOneWidget);
    });
  }

  testWidgets('远跳后才进入预取范围的前段首测缩短，目标仍按同帧最终前缀对齐', (tester) async {
    const target = ValueKey('target');
    var built = 0;
    await tester.pumpWidget(
      host([
        const SizedBox(height: 3000),
        VirtualList.builder(
          itemCount: 2,
          itemBuilder: (_, _) {
            built++;
            return const SizedBox(height: 40);
          },
        ),
        VirtualList.builder(
          key: target,
          padding: const .only(top: 10),
          itemCount: 100,
          itemExtent: 40,
          itemBuilder: (_, i) => SizedBox(key: ValueKey(i)),
        ),
      ], spacing: 5),
    );
    expect(built, 0);
    final scroll = driver.currentState!;
    final values = <double>[];
    scroll.offsetListenable.addListener(() => values.add(scroll.offset));
    final pending = scroll.jumpToIndex(0, listKey: target);
    await tester.pump();
    expect(built, greaterThan(0));
    expect(scroll.offset, 3100);
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dy, 0);
    expect(await pending, isTrue);
    expect(values, [3100]);
  });

  testWidgets('V5 离窗目标只接受最后一次定位；像素命令和移除打断行定位', (tester) async {
    const first = ValueKey(1), second = ValueKey(2);
    Widget list(Key rows) => VirtualList.builder(
      scrollCacheExtent: const .pixels(0),
      key: rows,
      itemCount: 100,
      itemExtent: 40,
      itemBuilder: (_, _) => const SizedBox(),
    );
    await tester.pumpWidget(host([list(first), const SizedBox(height: 100), list(second)]));
    expect(await driver.currentState!.jumpToIndex(10), isFalse);
    final old = driver.currentState!.jumpToIndex(10, listKey: first);
    final next = driver.currentState!.jumpToIndex(20, listKey: second);
    await tester.pump();
    expect(await old, isFalse);
    expect(await next, isTrue);
    expect(driver.currentState!.offset, 4900);
    final back = driver.currentState!.jumpToIndex(11, listKey: first);
    await tester.pump();
    expect(await back, isTrue);
    expect(driver.currentState!.offset, 440);
    final canceled = driver.currentState!.jumpToIndex(7, listKey: second);
    driver.currentState!.jumpTo(100);
    await tester.pump();
    expect(await canceled, isFalse);
    expect(driver.currentState!.offset, 100);
    final removed = driver.currentState!.jumpToIndex(7, listKey: second);
    await tester.pumpWidget(host([list(first)]));
    expect(await removed, isFalse);
    expect(driver.currentState!.hasList(listKey: second), isFalse);
  });

  for (final cache in const <ScrollCacheExtent>[.pixels(0), .pixels(250), .viewport(1)]) {
    testWidgets('V4 远跳不读取中间段类型、退出释放且不预建自然段 ${cache.value}', (tester) async {
      final probes = <int>{};
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Scroll(
            key: driver,
            children: <Widget>[
              for (var i = 0; i < 50; i++)
                VirtualList.recycler(
                  scrollCacheExtent: cache,
                  itemCount: 100,
                  itemExtent: i == 20 ? null : 40,
                  maxRecycledItems: 0,
                  itemType: (j) {
                    probes.add(i);
                    return 0;
                  },
                  itemBuilder: (_, _) => SizedBox(key: ValueKey('group-$i'), height: 40),
                ),
            ],
          ),
        ),
      );
      expect(probes, {0});
      for (var i = 0; i < 6; i++) {
        probes.clear();
        final end = i.isEven;
        driver.currentState!.jumpTo(end ? driver.currentState!.maxScrollExtent : 0);
        await tester.pump();
        expect(probes, {end ? 49 : 0});
        expect(find.byKey(ValueKey('group-${end ? 0 : 49}')), findsNothing);
      }
    });
  }
}
