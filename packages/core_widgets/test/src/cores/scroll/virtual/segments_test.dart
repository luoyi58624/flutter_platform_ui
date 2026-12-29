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
      scrollCacheExtent: const .pixels(0),
      onRefresh: refresh ? () async {} : null,
      spacing: spacing,
      builder: (context, viewport) => Padding(padding: padding, child: viewport),
      children: items,
    ),
  );

  testWidgets('V2 直接成员间距与段内行高各自计一次', (tester) async {
    final tail = GlobalKey();
    await tester.pumpWidget(
      host([
        const SizedBox(height: 100),
        VirtualList.builder(itemCount: 200, itemExtent: 40, itemBuilder: (_, i) => SizedBox(key: ValueKey(i))),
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
    Widget empty() => VirtualList.builder(itemCount: 0, itemBuilder: (_, _) => throw StateError('empty'));
    final last = GlobalKey();
    await tester.pumpWidget(
      host(
        [
          empty(),
          const SizedBox(height: 20),
          const SizedBox.shrink(),
          empty(),
          VirtualPadding(
            padding: const .all(5),
            child: VirtualPadding(padding: .zero, child: empty()),
          ),
          VirtualGrid.builder(crossAxisCount: 2, itemCount: 2, itemBuilder: (_, _) => const SizedBox(height: 60)),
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

  testWidgets('V5 离窗目标只接受最后一次定位；像素命令和移除打断行定位', (tester) async {
    const first = ValueKey(1), second = ValueKey(2);
    Widget list(Key rows) =>
        VirtualList.builder(key: rows, itemCount: 100, itemExtent: 40, itemBuilder: (_, _) => const SizedBox());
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
            scrollCacheExtent: cache,
            children: <Widget>[
              for (var i = 0; i < 50; i++)
                VirtualList.recycler(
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
