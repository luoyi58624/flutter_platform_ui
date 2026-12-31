import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show ViewportProbe, VirtualViewport;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GlobalKey<ScrollState> key;
  setUp(() => key = GlobalKey<ScrollState>());

  Widget host(
    List<Widget> segments, {
    Axis axis = .vertical,
    bool reverse = false,
    double height = 300,
    bool overflow = false,
    double inset = 0,
  }) => Directionality(
    textDirection: .ltr,
    child: Center(
      child: SizedBox(
        width: 300,
        height: height,
        child: Scroll(
          key: key,
          scrollbar: const NoScrollbar(),
          physics: .clamp,
          overflowX: overflow,
          scrollAxis: axis,
          reverse: reverse,
          builder: (_, viewport) => Padding(
            padding: .symmetric(vertical: inset),
            child: viewport,
          ),
          children: segments,
        ),
      ),
    ),
  );

  for (final remove in [false, true]) {
    testWidgets('无关换序保留离窗分隔宽度，实测变窄或删除后回收 remove=$remove', (tester) async {
      final ids = List.generate(100, (i) => i);
      var width = 800.0;
      Widget page() => host(
        [
          VirtualList.separated(
            itemCount: ids.length,
            findItemIndexCallback: (key) => ids.indexOf((key as ValueKey<int>).value),
            itemBuilder: (_, i) => SizedBox(key: ValueKey(ids[i]), width: 300, height: 20),
            separatorBuilder: (_, i) => SizedBox(key: ValueKey('gap$i'), width: ids[i] == 0 ? width : 300, height: 20),
          ),
        ],
        height: 500,
        overflow: true,
      );
      await tester.pumpWidget(page());
      final scroll = key.currentState!;
      (double, double) range() => (scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max);
      await scroll.scrollTo(x: 250, y: 1800);
      await tester.pump();
      expect(range(), (250, 500));
      ids[45] = 46;
      ids[46] = 45;
      await tester.pumpWidget(page());
      expect(find.byKey(const ValueKey('gap0')), findsNothing);
      expect(range(), (250, 500));
      if (remove) {
        scroll.notifyItemsRemoved(0, 1);
        ids.removeAt(0);
        await tester.pumpWidget(page());
        expect(find.byKey(const ValueKey('gap0')), findsNothing);
        expect(range(), (0, 0));
      } else {
        width = 400;
        scroll.jumpTo(0);
        await tester.pumpWidget(page());
        expect(tester.getSize(find.byKey(const ValueKey('gap0'))).width, 400);
        expect(range(), (100, 100));
      }
    });
  }

  for (final axis in Axis.values) {
    for (final reverse in [false, true]) {
      testWidgets('远段预算越过零预算近段，不扩大邻段语义与开窗 $axis reverse=$reverse', (tester) async {
        final near = <int>{}, far = <int>{};
        await tester.pumpWidget(
          host(
            [
              const SizedBox(width: 400, height: 400),
              VirtualList.builder(
                scrollCacheExtent: const .pixels(0),
                itemCount: 2,
                itemExtent: 50,
                itemBuilder: (_, i) {
                  near.add(i);
                  return SizedBox(key: ValueKey('near$i'));
                },
              ),
              Builder(
                builder: (_) => VirtualGrid.builder(
                  scrollCacheExtent: const .pixels(240),
                  crossAxisCount: 2,
                  mainAxisExtent: 40,
                  itemCount: 100,
                  itemBuilder: (_, i) {
                    far.add(i);
                    return SizedBox(key: ValueKey('far$i'));
                  },
                ),
              ),
              VirtualMasonry.builder(
                scrollCacheExtent: const .viewport(0),
                crossAxisCount: 1,
                itemCount: 80,
                itemBuilder: (_, i) => SizedBox(key: ValueKey('end$i'), width: 40, height: 40),
              ),
            ],
            axis: axis,
            reverse: reverse,
          ),
        );
        expect(near, isEmpty);
        expect(far, {0, 1});
        final root = tester.renderObject<RenderBox>(find.byType(VirtualViewport));
        final clips = <double>[];
        root.visitChildrenForSemantics((child) {
          final clip = root.describeSemanticsClip(child)!;
          clips.add((clip.width - root.size.width) / 2);
        });
        expect(clips.last, 240);
        expect(find.byKey(const ValueKey('far0')).hitTestable(), findsNothing);
        key.currentState!.jumpTo(2550);
        await tester.pump();
        expect(find.byKey(const ValueKey('end2')), findsOneWidget);
        expect(find.byKey(const ValueKey('far0')), findsNothing);
        key.currentState!.jumpTo(0);
        await tester.pump();
        expect(find.byKey(const ValueKey('end2')), findsNothing);
        expect(find.byKey(const ValueKey('far0')), findsOneWidget);
        expect(near, isEmpty);
      });
    }
  }

  testWidgets('仅更新预算 0 → 一屏 → 0，使用 builder 内实际窗口，保留节点与离窗宽度', (tester) async {
    final row = GlobalKey();
    var builds = 0;
    Widget page(ScrollCacheExtent cache) => host(
      [
        VirtualList.builder(
          scrollCacheExtent: cache,
          itemCount: 1000,
          itemExtent: 40,
          itemBuilder: (_, i) {
            builds++;
            return SizedBox(key: i == 45 ? row : ValueKey(i), width: i == 0 ? 800 : 300);
          },
        ),
      ],
      overflow: true,
      inset: 30,
    );
    await tester.pumpWidget(page(const .pixels(0)));
    expect(builds, 6);
    final scroll = key.currentState!;
    await scroll.scrollTo(x: 250, y: 1800);
    await tester.pump();
    final element = row.currentContext;
    expect(element, isNotNull);
    await tester.pumpWidget(page(const .viewport(1)));
    expect(row.currentContext, same(element));
    expect(find.byKey(const ValueKey(39)), findsOneWidget);
    expect(find.byKey(const ValueKey(38)), findsNothing);
    expect(find.byKey(const ValueKey(56)), findsOneWidget);
    expect(find.byKey(const ValueKey(57)), findsNothing);
    await tester.pumpWidget(page(const .pixels(0)));
    expect(row.currentContext, same(element));
    expect(find.byKey(const ValueKey(39)), findsNothing);
    expect(find.byKey(const ValueKey(51)), findsNothing);
    expect((scroll.offset2D, scroll.dimensionsOf(.horizontal)!.max), (const Offset(250, 1800), 500));
    final before = builds;
    await scroll.scrollTo(x: 100);
    await tester.pump();
    expect(builds, before);
  });

  testWidgets('滚动静止时远段预算扩大立即入窗，缩小立即释放；近段不受影响', (tester) async {
    final near = <int>[];
    final first = GlobalKey();
    Widget page(double cache) => host([
      const SizedBox(height: 400),
      VirtualList.builder(
        scrollCacheExtent: const .pixels(0),
        itemCount: 2,
        itemExtent: 50,
        itemBuilder: (_, i) {
          near.add(i);
          return const SizedBox();
        },
      ),
      VirtualGrid.recycler(
        scrollCacheExtent: .pixels(cache),
        crossAxisCount: 1,
        itemCount: 50,
        mainAxisExtent: 40,
        maxRecycledItems: 0,
        itemBuilder: (_, _) => SizedBox(key: first),
      ),
    ]);
    await tester.pumpWidget(page(0));
    expect(first.currentContext, isNull);
    await tester.pumpWidget(page(240));
    expect(first.currentContext, isNotNull);
    await tester.pumpWidget(page(0));
    expect(first.currentContext, isNull);
    expect(near, isEmpty);
  });

  for (final policy in const <ScrollCacheExtent>[
    .pixels(-1),
    .pixels(double.nan),
    .viewport(double.infinity),
    .viewport(-1),
    .viewport(double.maxFinite),
  ]) {
    testWidgets('非法预算或换算溢出给出明确诊断 $policy', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await tester.pumpWidget(
          host([
            VirtualList.builder(
              scrollCacheExtent: policy,
              itemCount: 1,
              itemBuilder: (_, _) => const SizedBox(height: 40),
            ),
          ]),
        );
      } finally {
        FlutterError.onError = previous;
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(errors.first.exceptionAsString(), contains('scrollCacheExtent'));
    });
  }

  testWidgets('空窗口不创建预取行，恢复时按新视口解析比例', (tester) async {
    var builds = 0;
    Widget page(double height) => host([
      VirtualList.recycler(
        scrollCacheExtent: const .viewport(.5),
        itemCount: 100,
        itemExtent: 40,
        itemBuilder: (_, _) {
          builds++;
          return const SizedBox();
        },
      ),
    ], height: height);
    await tester.pumpWidget(page(0));
    expect(builds, 0);
    await tester.pumpWidget(page(240));
    expect(builds, 9);
  });

  testWidgets('一万普通兄弟之后的大预算段仅开相交行，不逐帧扫描中间兄弟', (tester) async {
    final visits = <String, int>{};
    var builds = 0;
    await tester.pumpWidget(
      host([
        for (var i = 0; i < 10000; i++) const SizedBox(height: 10),
        VirtualList.builder(
          scrollCacheExtent: const .pixels(99600),
          itemCount: 10000,
          itemExtent: 40,
          itemBuilder: (_, i) {
            builds++;
            return SizedBox(key: ValueKey(i));
          },
        ),
      ]),
    );
    expect(builds, 0);
    ViewportProbe.onVisit = (phase) => visits[phase] = (visits[phase] ?? 0) + 1;
    addTearDown(() => ViewportProbe.onVisit = null);
    key.currentState!.jumpTo(140);
    await tester.pump();
    expect(builds, 1);
    expect(find.byKey(const ValueKey(0)), findsOneWidget);
    expect(visits['scroll'], lessThan(128));
    expect(visits['layout'], lessThan(128));
    debugPrint('P5 work 10000: $visits builds=$builds');
    key.currentState!.jumpTo(0);
    await tester.pump();
    expect(find.byKey(const ValueKey(0)), findsNothing);
  }, semanticsEnabled: false);
}
