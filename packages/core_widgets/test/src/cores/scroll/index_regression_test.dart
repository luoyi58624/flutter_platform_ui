import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final view = find.byType(Scroll);
  ScrollState state(WidgetTester tester) => tester.state<ScrollState>(view);

  Widget host(Widget child) => EventEngin.root(
    child: Directionality(
      textDirection: .ltr,
      child: Center(child: SizedBox(width: 300, height: 500, child: child)),
    ),
  );

  Widget rows({int count = 100, bool wideFirst = false, double width = 300}) => VirtualList.builder(
    itemCount: count,
    itemExtent: 40,
    itemBuilder: (_, index) => SizedBox(key: ValueKey(index), width: wideFirst && index == 0 ? 800 : width),
  );

  Widget page({bool cross = false, bool keep = true, int count = 100, String? restorationId}) => Scroll(
    key: const PageStorageKey('items'),
    physics: .clamp,
    scrollbar: const NoScrollbar(),
    overflowX: cross,
    keepOffset: keep,
    restorationId: restorationId,
    children: [rows(count: count, width: cross ? 800 : 300)],
  );

  Future<void> locate(WidgetTester tester, int index) async {
    final pending = state(tester).jumpToIndex(index);
    await tester.pumpAndSettle();
    expect(await pending, isTrue);
  }

  for (final reverse in [false, true]) {
    testWidgets('短列表末行可借用后续普通段的行程对齐视口起边 reverse=$reverse', (tester) async {
      await tester.pumpWidget(
        host(
          Scroll(
            reverse: reverse,
            physics: .clamp,
            scrollbar: const NoScrollbar(),
            children: [rows(count: 10), const SizedBox(height: 1000)],
          ),
        ),
      );
      expect(state(tester).maxScrollExtent, 900);
      await locate(tester, 9);
      expect(state(tester).offset, 360);
      final item = tester.getRect(find.byKey(const ValueKey(9)));
      final bounds = tester.getRect(view);
      expect(reverse ? item.bottom : item.top, reverse ? bounds.bottom : bounds.top);
    });
  }

  testWidgets('等价重建保留离窗宽行的横向行程，删除该行后回收行程', (tester) async {
    Widget list({bool removeFirst = false}) => host(
      Scroll(
        overflowX: true,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [rows(count: removeFirst ? 99 : 100, wideFirst: !removeFirst)],
      ),
    );
    await tester.pumpWidget(list());
    final scroll = state(tester);
    await scroll.scrollTo(x: 250, y: 1800);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(0)), findsNothing);
    expect(scroll.offset2D, const Offset(250, 1800));
    await tester.pumpWidget(list());
    await tester.pumpAndSettle();
    expect(state(tester), same(scroll));
    expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
    scroll.notifyItemsRemoved(0, 1);
    await tester.pumpWidget(list(removeFirst: true));
    await tester.pumpAndSettle();
    expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (0, 0));
  });

  for (final at in [100, 0]) {
    testWidgets('在 $at 插入窄行保留未改动的离窗宽行，按新序号删除后回收横向行程', (tester) async {
      final ids = List.generate(100, (i) => i);
      var builds = 0;
      Widget list() => host(
        Scroll(
          overflowX: true,
          physics: .clamp,
          scrollbar: const NoScrollbar(),
          children: [
            VirtualList.builder(
              itemCount: ids.length,
              itemExtent: 40,
              findChildIndexCallback: at == 0 ? (key) => ids.indexOf((key as ValueKey<int>).value) : null,
              itemBuilder: (_, index) {
                final id = ids[index];
                if (id == 0) builds++;
                return SizedBox(key: ValueKey(id), width: id == 0 ? 800 : 300);
              },
            ),
          ],
        ),
      );
      await tester.pumpWidget(list());
      final scroll = state(tester);
      await scroll.scrollTo(x: 250, y: 1800);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(0)), findsNothing);
      final before = builds;
      scroll.notifyItemsInserted(at, 1);
      ids.insert(at, 100);
      await tester.pumpWidget(list());
      await tester.pumpAndSettle();
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
      expect(scroll.offset, at == 0 ? 1840 : 1800);
      expect(builds, before);

      final peak = ids.indexOf(0);
      scroll.notifyItemsRemoved(peak, 1);
      ids.removeAt(peak);
      await tester.pumpWidget(list());
      await tester.pumpAndSettle();
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (0, 0));
      expect(builds, before);
    });
  }

  testWidgets('同帧删峰值再补窄行，总数不变时保留离窗次宽行', (tester) async {
    final widths = [800.0, 600.0, ...List.filled(98, 300.0)];
    Widget list() => host(
      Scroll(
        overflowX: true,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [
          VirtualList.builder(
            itemCount: widths.length,
            itemExtent: 40,
            itemBuilder: (_, i) => SizedBox(width: widths[i]),
          ),
        ],
      ),
    );
    await tester.pumpWidget(list());
    final scroll = state(tester);
    await scroll.scrollTo(x: 450, y: 1800);
    await tester.pumpAndSettle();
    scroll.notifyItemsRemoved(0, 1);
    widths.removeAt(0);
    scroll.notifyItemsInserted(99, 1);
    widths.add(300);
    await tester.pumpWidget(list());
    await tester.pumpAndSettle();
    expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (300, 300));
  });

  group('按 Key 迁移离窗宽度', () {
    late List<int> ids;
    final lookedUp = <int>{};
    setUp(() {
      ids = List.generate(100, (i) => i);
      lookedUp.clear();
    });

    Widget list({double peak = 800, double runnerUp = 300}) => host(
      Scroll(
        overflowX: true,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [
          VirtualList.builder(
            itemCount: ids.length,
            itemExtent: 40,
            findChildIndexCallback: (key) {
              final id = (key as ValueKey<int>).value;
              lookedUp.add(id);
              return ids.indexOf(id);
            },
            itemBuilder: (_, i) => SizedBox(
              key: ValueKey(ids[i]),
              width: switch (ids[i]) {
                0 => peak,
                1 => runnerUp,
                _ => 300,
              },
            ),
          ),
        ],
      ),
    );
    Future<ScrollState> leavePeak(WidgetTester tester, {double runnerUp = 300}) async {
      await tester.pumpWidget(list(runnerUp: runnerUp));
      final scroll = state(tester);
      await scroll.scrollTo(x: 250, y: 1800);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(0)), findsNothing);
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
      lookedUp.clear();
      return scroll;
    }

    for (final (width, runnerUp, max) in [(400.0, 300.0, 100.0), (300.0, 300.0, 0.0), (400.0, 600.0, 300.0)]) {
      testWidgets('离窗 Key 互换后先回访新槽，按实测宽度 $width 与次峰 $runnerUp 回收行程', (tester) async {
        final scroll = await leavePeak(tester, runnerUp: runnerUp);
        expect(find.byKey(const ValueKey(90)), findsNothing);
        ids[0] = 90;
        ids[90] = 0;
        await tester.pumpWidget(list(peak: width, runnerUp: runnerUp));
        expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
        expect(lookedUp, isNot(contains(0)));
        scroll.jumpTo(3500);
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byKey(const ValueKey(0))).width, width);
        expect(find.byKey(const ValueKey(90)), findsNothing);
        expect(lookedUp, isNot(contains(1)), reason: '不回查无关离窗次峰');
        expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (max.clamp(0, 250), max));
      });
    }

    testWidgets('离窗 Key 互换后先回访原槽，宽度随原 Key 迁移，删除时才回收', (tester) async {
      final scroll = await leavePeak(tester);
      ids[0] = 90;
      ids[90] = 0;
      await tester.pumpWidget(list());
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(90)), findsOneWidget);
      expect(find.byKey(const ValueKey(0)), findsNothing);
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
      scroll.notifyItemsRemoved(90, 1);
      ids.removeAt(90);
      await tester.pumpWidget(list());
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (0, 0));
    });

    testWidgets('离窗峰值移入次峰旧槽，继续迁移被挤出的次峰', (tester) async {
      final scroll = await leavePeak(tester, runnerUp: 600);
      ids[0] = 90;
      ids[1] = 0;
      ids[90] = 1;
      await tester.pumpWidget(list(peak: 400, runnerUp: 600));
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey(0))).width, 400);
      expect(find.byKey(const ValueKey(1)), findsNothing);
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 300));
    });

    for (final append in [false, true]) {
      testWidgets('按 Key 重排并缩窄原峰值，旧序号不再贡献离窗宽度 append=$append', (tester) async {
        final scroll = await leavePeak(tester);
        ids[0] = 45;
        ids[45] = 0;
        if (append) {
          scroll.notifyItemsInserted(100, 1);
          ids.add(100);
        }
        await tester.pumpWidget(list(peak: 400));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey(0)), findsOneWidget);
        expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (100, 100));
      });
    }

    testWidgets('仅交换可见行不丢离窗峰值，后续纯尾增不回查离窗 Key', (tester) async {
      final scroll = await leavePeak(tester);
      ids[45] = 46;
      ids[46] = 45;
      await tester.pumpWidget(list());
      await tester.pumpAndSettle();
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
      lookedUp.clear();
      scroll.notifyItemsInserted(100, 1);
      ids.add(100);
      await tester.pumpWidget(list());
      expect(lookedUp, isNot(contains(0)));
      expect(find.byKey(const ValueKey(0)), findsNothing);
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
    });

    testWidgets('离窗峰值随 Key 换到新序号，删除后由离窗次峰接管', (tester) async {
      final scroll = await leavePeak(tester, runnerUp: 600);
      ids[0] = 10;
      ids[10] = 0;
      ids[45] = 46;
      ids[46] = 45;
      await tester.pumpWidget(list(runnerUp: 600));
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 500));
      scroll.notifyItemsRemoved(10, 1);
      ids.removeAt(10);
      await tester.pumpWidget(list(runnerUp: 600));
      expect(find.byKey(const ValueKey(1)), findsNothing);
      expect((scroll.offset2D.dx, scroll.dimensionsOf(.horizontal)!.max), (250, 300));
    });
  });

  testWidgets('缩短当前宽行时退回离窗次宽行，纯横移不重建列表', (tester) async {
    var builds = 0;
    Widget list(double width) => host(
      Scroll(
        overflowX: true,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [
          VirtualList.builder(
            itemCount: 10000,
            itemExtent: 40,
            itemBuilder: (_, index) {
              builds++;
              return SizedBox(
                width: index == 0
                    ? 600
                    : index == 90
                    ? width
                    : 300,
              );
            },
          ),
        ],
      ),
    );
    await tester.pumpWidget(list(800));
    final scroll = state(tester);
    expect(scroll.dimensionsOf(.horizontal)!.max, 300);
    await locate(tester, 90);
    expect(scroll.dimensionsOf(.horizontal)!.max, 500);
    expect(builds, lessThan(100));
    final before = builds;
    await scroll.scrollTo(x: 450);
    await tester.pumpAndSettle();
    expect(builds, before);
    await tester.pumpWidget(list(400));
    await tester.pumpAndSettle();
    expect(scroll.dimensionsOf(.horizontal)!.max, 300);
    expect(scroll.offset2D, const Offset(300, 3600));
  });

  for (final keep in [true, false]) {
    testWidgets('行定位停稳后按 keepOffset 恢复最终坐标而非之前的像素命令 keep=$keep', (tester) async {
      final bucket = PageStorageBucket();
      Widget stored() => host(
        PageStorage(
          bucket: bucket,
          child: page(keep: keep),
        ),
      );
      await tester.pumpWidget(stored());
      state(tester).jumpTo(80);
      await locate(tester, 30);
      expect(state(tester).offset, 1200);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(stored());
      expect(state(tester).offset, keep ? 1200 : 0);
    });
  }

  testWidgets('系统恢复同时保存行定位的终点和横向位置', (tester) async {
    await tester.pumpWidget(
      RootRestorationScope(
        restorationId: 'root',
        child: host(page(cross: true, restorationId: 'list')),
      ),
    );
    await tester.pumpAndSettle();
    await state(tester).scrollTo(x: 250, y: 80);
    await locate(tester, 30);
    expect(state(tester).offset2D, const Offset(250, 1200));
    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(state(tester).offset2D, const Offset(250, 1200));
  });

  testWidgets('行定位向监听者和祖先各提交一次最终位移，不重复报告未变的尺寸', (tester) async {
    final offsets = <double>[], updates = <double>[], metrics = <Axis>[];
    await tester.pumpWidget(
      host(
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) {
            if (n.depth == 0) metrics.add(n.metrics.axis);
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0 && n is ScrollUpdateNotification) {
                expect(n.metrics.pixels, Scroll.of(n.context!).offset);
                updates.add(n.metrics.pixels);
              }
              return false;
            },
            child: page(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    metrics.clear();
    updates.clear();
    final offset = state(tester).offsetListenable;
    offset.addListener(() => offsets.add(offset.value));
    await locate(tester, 30);
    expect(state(tester).offset, 1200);
    await locate(tester, 30);
    await locate(tester, 99);
    await locate(tester, 99);
    expect(offsets, [1200, 3500]);
    expect(updates, [1200, 3500]);
    expect(metrics, isEmpty);
  });

  for (final takeover in ['row', 'pixel', 'unmount']) {
    testWidgets('停稳监听同步接管行定位，两个请求各完成一次：$takeover', (tester) async {
      await tester.pumpWidget(host(page()));
      final scroll = state(tester);
      final animation = scroll.animateTo(1000, duration: const .new(seconds: 1));
      expect(scroll.isScrolling.value, isTrue);
      final outer = <bool>[], inner = <bool>[];
      var took = false;
      scroll.isScrolling.addListener(() {
        if (took || scroll.isScrolling.value) return;
        took = true;
        if (takeover == 'pixel') {
          scroll.jumpTo(700);
        } else {
          scroll.jumpToIndex(20).then(inner.add);
        }
      });
      scroll.jumpToIndex(10).then(outer.add);
      if (takeover == 'unmount') {
        await tester.pumpWidget(const SizedBox.shrink());
      } else {
        await tester.pump();
        expect(scroll.offset, takeover == 'pixel' ? 700 : 800);
      }
      await animation;
      expect(took, isTrue);
      expect(outer, [false]);
      expect(inner, [if (takeover != 'pixel') takeover == 'row']);
    });
  }

  testWidgets('通知增删时定位跟随原行，等量替换被删目标也要取消', (tester) async {
    await tester.pumpWidget(host(page()));
    final scroll = state(tester);
    final moved = scroll.jumpToIndex(30);
    scroll.notifyItemsInserted(10, 2);
    await tester.pumpWidget(host(page(count: 102)));
    expect(await moved, isTrue);
    expect(scroll.offset, 1280);
    final removed = scroll.jumpToIndex(60);
    scroll.notifyItemsRemoved(59, 2);
    scroll.notifyItemsInserted(59, 2);
    await tester.pumpWidget(host(page(count: 102)));
    expect(await removed, isFalse);
    expect(scroll.offset, 1280);
  });

  testWidgets('行定位后滑块命中位置随实际偏移更新，不依赖尺寸变化', (tester) async {
    await tester.pumpWidget(host(Scroll(scrollbar: const .new(alwaysVisible: true), children: [rows()])));
    await tester.pumpAndSettle();
    final bar = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter);
    final painter = tester.widget<CustomPaint>(bar).foregroundPainter! as ScrollbarPainter;
    bool hits(double y) => painter.hitTestOnlyThumbInteractive(.new(297, y), .mouse);
    expect(hits(30), isTrue);
    await locate(tester, 30);
    expect(hits(30), isFalse);
    expect(hits(180), isTrue);
  });

  for (final command in ['scrollToStart', 'scrollTo', 'visible', 'stop', 'remove', 'cross']) {
    testWidgets('同帧命令按轴决定是否取消待定位行：$command', (tester) async {
      final cross = command == 'cross';
      await tester.pumpWidget(host(page(cross: cross)));
      final scroll = state(tester);
      final pending = scroll.jumpToIndex(30);
      switch (command) {
        case 'scrollToStart':
          await scroll.scrollToStart();
        case 'scrollTo':
          await scroll.scrollTo(y: 0);
        case 'visible':
          await scroll.ensureVisible(tester.element(find.byKey(const ValueKey(0))));
        case 'stop':
          scroll.stop();
        case 'remove':
          await tester.pumpWidget(host(page(count: 10)));
        case 'cross':
          await scroll.scrollTo(x: 150);
      }
      await tester.pumpAndSettle();
      expect((await pending, scroll.offset2D), cross ? (true, const Offset(150, 1200)) : (false, Offset.zero));
    });
  }
}
