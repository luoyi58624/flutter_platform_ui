import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout.dart';
import '../cores/div/support/el_test_app.dart';

Future<void> _pump(
  WidgetTester tester,
  PageDriver? pages, {
  GlobalKey<ScrollState>? inner,
  ValueChanged<int>? onChanged,
}) => tester.pumpWidget(
  ElTestApp(
    home: TestFrame(
      child: TestBox(
        width: 300,
        height: 400,
        child: PageView(
          controller: pages,
          physics: .clamp,
          onPageChanged: onChanged,
          children: [
            KeyedSubtree(
              key: ValueKey('inner'),
              child: Scroll(
                key: inner,
                physics: .clamp,
                children: [TestBox(height: 1200, child: Text('第一页'))],
              ),
            ),
            Text('第二页'),
            Text('第三页'),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('超宽末页保留页内进度，当前页、回调和越界命令使用合法页码', (tester) async {
    final pages = PageDriver(viewportFraction: 2, initialPage: 99);
    addTearDown(pages.dispose);
    final changes = <int>[];
    Widget frame(int count) => Directionality(
      textDirection: .ltr,
      child: Center(
        child: SizedBox(
          width: 300,
          height: 120,
          child: PageView(
            controller: pages,
            onPageChanged: changes.add,
            children: [for (var i = 0; i < count; i++) SizedBox(key: ValueKey(i))],
          ),
        ),
      ),
    );
    await tester.pumpWidget(frame(3));
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    expect(scroll.offset, 1200);
    pages.jumpToPage(0);
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    expect(pages.page, 2.5);
    expect(changes, [0, 2]);
    expect(PageView.isCurrent(tester.renderObject(find.byKey(const ValueKey(2)))), isTrue);
    await pages.previousPage(duration: .zero);
    expect(pages.page, 1);
    pages.jumpToPage(99);
    expect(scroll.offset, 1200);
    pages.jumpToPage(-1);
    expect(scroll.offset, 0);
    final animation = pages.animateToPage(99, duration: const .new(milliseconds: 100));
    await tester.pumpAndSettle();
    await animation;
    expect(scroll.offset, 1200);
    changes.clear();
    await tester.pumpWidget(frame(0));
    pages.jumpToPage(1);
    await pages.animateToPage(1, duration: .zero);
    expect(changes, isEmpty);
    expect(scroll.offset, 0);
  });

  testWidgets('拖动后进入分页吸附，即使速度已低也不提前命中下一页', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await _pump(tester, pages);
    final scroll = tester.state<ScrollState>(find.byType(Scroll).first);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await gesture.moveBy(Offset(-30, 0), timeStamp: Duration(milliseconds: 16));
    await tester.pump();
    await gesture.moveBy(Offset(-50, 0), timeStamp: Duration(milliseconds: 32));
    await tester.pump();
    expect(scroll.isScrolling.value, isTrue);
    expect(scroll.offset, inExclusiveRange(0, scroll.viewportDimension));
    expect(pages.isScrolling, isTrue);
    expect(find.byType(Scrollable), findsNothing);
    await gesture.up(timeStamp: Duration(milliseconds: 33));
    await tester.pump(Duration(milliseconds: 16));
    expect(scroll.isScrolling.value, isTrue);
    expect(find.byType(Scrollable), findsNothing);
    await tester.pump(const .new(milliseconds: 260));
    final next = find.byWidgetPredicate((w) => w is Text && w.data == '第二页');
    expect(scroll.velocity.abs(), inExclusiveRange(0, 240));
    expect(next, findsOneWidget);
    expect(next.hitTestable(), findsNothing);
    await tester.pumpAndSettle();
    expect(pages.page, 1);
    expect(pages.isScrolling, isFalse);
    expect(next.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animateToPage 途中新指针直接滚动内层，不需要先点击停止动画', (tester) async {
    final pages = PageDriver();
    final inner = GlobalKey<ScrollState>();
    addTearDown(pages.dispose);
    await _pump(tester, pages, inner: inner);
    final animation = pages.animateToPage(1, duration: Duration(seconds: 1), curve: Curves.linear);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 200));
    final scroll = tester.state<ScrollState>(find.byType(Scroll).first);
    expect(scroll.isScrolling.value, isTrue);
    expect(scroll.offset, closeTo(scroll.viewportDimension * .2, .01));
    expect(find.byType(Scrollable), findsNothing);
    // 第一页此时仍有 240px 可见宽度，命中其可见内容而非移出视口的部分。
    final topLeft = tester.getTopLeft(find.byType(PageView));
    final gesture = await tester.startGesture(topLeft + Offset(100, 200));
    await gesture.moveBy(Offset(0, -30));
    await tester.pump();
    await gesture.moveBy(Offset(0, -60));
    await tester.pump();
    expect(inner.currentState!.offset, greaterThan(0));
    await gesture.up();
    await tester.pumpAndSettle();
    await animation;
    expect(tester.takeException(), isNull);
  });

  testWidgets('外部 PageDriver 保留初始页、分页比例、替换和释放能力', (tester) async {
    final first = PageDriver(initialPage: 1, viewportFraction: .8);
    final next = PageDriver(viewportFraction: .6);
    addTearDown(first.dispose);
    addTearDown(next.dispose);
    final changes = <int>[];
    await _pump(tester, first, onChanged: changes.add);
    expect(first.page, 1);
    expect(first.viewportFraction, .8);
    await tester.pump();
    expect(changes, isEmpty);
    await _pump(tester, next, onChanged: changes.add);
    expect(first.attached, isFalse);
    expect(next.attached, isTrue);
    expect(next.page, 1);
    expect(next.viewportFraction, .6);
    next.jumpToPage(2);
    await tester.pumpAndSettle();
    expect(next.page, 2);
    await _pump(tester, null);
    expect(next.attached, isFalse);
    final scroll = tester.state<ScrollState>(find.byType(Scroll).first);
    expect(scroll.viewportDimension, 300);
    expect(scroll.offset, 600, reason: '无外部控制器时依然留在第 2 页，每页恢复到整屏宽度');
    expect(scroll.maxScrollExtent, 600);
    await tester.pumpWidget(TestBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('分页存的是页码：卸载换宽度和回到第 0 页都不丢位置', (tester) async {
    final bucket = PageStorageBucket();
    final pages = PageDriver(initialPage: 1, viewportFraction: .8);
    addTearDown(pages.dispose);
    Future<void> show(double width) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: PageStorage(
          bucket: bucket,
          child: Center(
            child: SizedBox(
              width: width,
              height: 200,
              child: PageView.builder(
                key: const PageStorageKey('slides'),
                controller: pages,
                itemBuilder: (_, i) => Text('第 $i 页'),
                itemCount: 6,
              ),
            ),
          ),
        ),
      ),
    );
    await show(300);
    expect(pages.page, 1);
    pages.jumpToPage(3);
    await tester.pumpWidget(const SizedBox.shrink());
    await show(500);
    expect(pages.page, 3);
    await show(400);
    expect(pages.page, 3);
    pages.jumpToPage(0);
    await tester.pumpWidget(const SizedBox.shrink());
    await show(300);
    expect(pages.page, 0);
  });

  testWidgets('共享页码按各自视口换算；相邻页是否在前台不受兄弟分页影响', (tester) async {
    final pages = PageDriver(viewportFraction: .8);
    addTearDown(pages.dispose);
    Widget panel(String name, double width) => SizedBox(
      width: width,
      height: 160,
      child: PageView.builder(
        controller: pages,
        allowImplicitScrolling: true,
        itemCount: 4,
        itemBuilder: (_, index) => SizedBox.expand(key: ValueKey('$name-$index')),
      ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Row(children: [panel('a', 250), panel('b', 400)]),
      ),
    );
    final first = tester.state<ScrollState>(find.byType(Scroll).first);
    final second = tester.state<ScrollState>(find.byType(Scroll).last);
    pages.jumpToPage(1);
    await tester.pump();
    expect(first.offset, 200);
    expect(second.offset, 320);
    first.jumpTo(400);
    await tester.pump();
    expect(pages.page, 1);
    bool current(String key) => PageView.isCurrent(tester.renderObject(find.byKey(ValueKey(key))));
    expect(current('a-1'), isFalse);
    expect(current('a-2'), isTrue);
    expect(current('b-1'), isTrue);
    final done = pages.animateToPage(3, duration: const .new(milliseconds: 120));
    await tester.pumpAndSettle();
    await done;
    expect(first.offset, 600);
    expect(second.offset, 960);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(pages.attached, isFalse);
    expect(pages.page, isNull);
  });

  testWidgets('系统恢复保留分页进度，即使 keepPage 关闭也不将分数页当像素', (tester) async {
    final pages = PageDriver(initialPage: 1, keepPage: false);
    addTearDown(pages.dispose);
    await tester.pumpWidget(
      RootRestorationScope(
        restorationId: 'root',
        child: Directionality(
          textDirection: .ltr,
          child: PageView.builder(
            controller: pages,
            restorationId: 'slides',
            itemCount: 5,
            itemBuilder: (_, index) => Text('第 $index 页'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    scroll.jumpTo(2.5 * scroll.viewportDimension);
    await tester.pump();
    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(pages.page, 2.5);
  });
}
