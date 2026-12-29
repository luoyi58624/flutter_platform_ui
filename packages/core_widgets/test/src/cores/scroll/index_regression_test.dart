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
