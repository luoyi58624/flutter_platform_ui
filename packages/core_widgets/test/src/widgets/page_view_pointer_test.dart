import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout.dart';
import '../cores/div/support/el_test_app.dart';

Future<void> _pump(WidgetTester tester, PageDriver? pages, {ScrollDriver? inner, ValueChanged<int>? onChanged}) =>
    tester.pumpWidget(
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
                Scroll(
                  key: ValueKey('inner'),
                  controller: inner,
                  physics: .clamp,
                  children: [TestBox(height: 1200, child: Text('第一页'))],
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
  testWidgets('拖动后进入分页吸附，即使速度已低也不提前命中下一页', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await _pump(tester, pages);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await gesture.moveBy(Offset(-30, 0), timeStamp: Duration(milliseconds: 16));
    await tester.pump();
    await gesture.moveBy(Offset(-50, 0), timeStamp: Duration(milliseconds: 32));
    await tester.pump();
    expect(pages.position.motion, ScrollMotion.drag);
    expect(find.byType(Scrollable), findsNothing);
    await gesture.up(timeStamp: Duration(milliseconds: 33));
    await tester.pump(Duration(milliseconds: 16));
    expect(pages.position.motion, ScrollMotion.fling);
    expect(find.byType(Scrollable), findsNothing);
    await tester.pump(const .new(milliseconds: 260));
    final next = find.byWidgetPredicate((w) => w is Text && w.data == '第二页');
    expect(pages.position.velocity.abs(), inExclusiveRange(0, 240));
    expect(next, findsOneWidget);
    expect(next.hitTestable(), findsNothing);
    await tester.pumpAndSettle();
    expect(pages.page, 1);
    expect(next.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animateToPage 途中新指针直接滚动内层，不需要先点击停止动画', (tester) async {
    final pages = PageDriver();
    final inner = ScrollDriver();
    addTearDown(pages.dispose);
    addTearDown(inner.dispose);
    await _pump(tester, pages, inner: inner);
    final animation = pages.animateToPage(1, duration: Duration(seconds: 1), curve: Curves.linear);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 200));
    expect(pages.position.motion, ScrollMotion.driven);
    expect(find.byType(Scrollable), findsNothing);
    // 第一页此时仍有 240px 可见宽度，命中其可见内容而非移出视口的部分。
    final topLeft = tester.getTopLeft(find.byType(PageView));
    final gesture = await tester.startGesture(topLeft + Offset(100, 200));
    await gesture.moveBy(Offset(0, -30));
    await tester.pump();
    await gesture.moveBy(Offset(0, -60));
    await tester.pump();
    expect(inner.offset, greaterThan(0));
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
    final scope = tester.widget<ScrollScope>(
      find.descendant(of: find.byType(PageView), matching: find.byType(ScrollScope)).first,
    );
    expect((scope.main.driver as PageDriver).viewportFraction, 1);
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
}
