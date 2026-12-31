import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final view = find.byType(Scroll);
  const body = ValueKey('body');
  const large = SizedBox(key: body, width: 600, height: 900);
  ScrollState state(WidgetTester tester) => tester.state<ScrollState>(view);
  Rect bounds(WidgetTester tester, Key key) => tester.getRect(find.byKey(key)).shift(-tester.getTopLeft(view));

  Widget page(
    List<Widget> children, {
    EdgeInsetsGeometry padding = const .all(16),
    Axis axis = .vertical,
    bool reverse = false,
    bool cross = false,
    TextDirection direction = .ltr,
    double spacing = 0,
  }) => EventEngin.root(
    child: Directionality(
      textDirection: direction,
      child: Center(
        child: SizedBox(
          width: 300,
          height: 500,
          child: Scroll(
            scrollAxis: axis,
            overflowX: cross && axis == .vertical,
            overflowY: cross && axis == .horizontal,
            reverse: reverse,
            padding: padding,
            spacing: spacing,
            physics: .clamp,
            scrollbar: const NoScrollbar(),
            children: children,
          ),
        ),
      ),
    ),
  );

  testWidgets('首尾内边距属于正文：起边滚走，末尾最后 16 像素才露出留白', (tester) async {
    await tester.pumpWidget(page(const [large]));
    final scroll = state(tester);
    expect(tester.getSize(view), const Size(300, 500));
    expect(scroll.viewportDimension, 500);
    expect(scroll.maxScrollExtent, 432);
    expect(bounds(tester, body), const Rect.fromLTWH(16, 16, 268, 900));
    scroll.jumpTo(16);
    await tester.pump();
    expect(bounds(tester, body).top, 0);
    scroll.jumpTo(416);
    await tester.pump();
    expect(bounds(tester, body).bottom, 500);
    await scroll.scrollToEnd();
    await tester.pump();
    expect(bounds(tester, body).bottom, 484);
  });

  for (final axis in Axis.values) {
    testWidgets('两轴行程都计入内边距，横纵留白都能滚走：主轴 ${axis.name}', (tester) async {
      await tester.pumpWidget(page(const [large], axis: axis, cross: true));
      final scroll = state(tester);
      expect(scroll.dimensionsOf(.horizontal), (viewport: 300.0, min: 0.0, max: 332.0));
      expect(scroll.dimensionsOf(.vertical), (viewport: 500.0, min: 0.0, max: 432.0));
      expect(bounds(tester, body).topLeft, const Offset(16, 16));
      await scroll.scrollTo(x: 16, y: 16);
      await tester.pump();
      expect(bounds(tester, body).topLeft, Offset.zero);
      await scroll.scrollTo(x: 332, y: 432);
      await tester.pump();
      expect(bounds(tester, body).bottomRight, const Offset(284, 484));
    });
  }

  for (final reverse in [false, true]) {
    testWidgets('普通项、间距、整页和段内留白各计一次，末行可对齐视口起边 reverse=$reverse', (tester) async {
      await tester.pumpWidget(
        page(
          [
            const SizedBox(height: 60),
            VirtualList.builder(
              padding: const .only(top: 4, bottom: 6),
              itemCount: 10,
              itemExtent: 40,
              itemBuilder: (_, index) => SizedBox(key: ValueKey(index)),
            ),
            const SizedBox(height: 720),
          ],
          padding: const .fromLTRB(11, 16, 19, 24),
          reverse: reverse,
          spacing: 8,
        ),
      );
      final scroll = state(tester);
      expect(scroll.maxScrollExtent, 16 + 60 + 8 + 4 + 400 + 6 + 8 + 720 + 24 - 500);
      final pending = scroll.jumpToIndex(9);
      await tester.pumpAndSettle();
      expect(await pending, isTrue);
      expect(scroll.offset, (reverse ? 24 + 6 : 16 + 4) + 60 + 8 + 9 * 40);
      expect(bounds(tester, const ValueKey(9)), Rect.fromLTWH(11, reverse ? 460 : 0, 270, 40));
    });

    testWidgets('RTL 的方向留白按阅读方向解析，反转仅改变起滚边 reverse=$reverse', (tester) async {
      await tester.pumpWidget(
        page(
          const [large],
          direction: .rtl,
          axis: .horizontal,
          reverse: reverse,
          padding: const .directional(start: 12, end: 20),
        ),
      );
      final scroll = state(tester);
      expect(scroll.maxScrollExtent, 332);
      final first = bounds(tester, body);
      expect(reverse ? first.left : first.right, reverse ? 20 : 288);
      await scroll.scrollToEnd();
      await tester.pump();
      final last = bounds(tester, body);
      expect(reverse ? last.right : last.left, reverse ? 288 : 20);
    });
  }

  for (final reverse in [false, true]) {
    testWidgets('横排 RTL 段独立解析方向留白，行跳转只累计一次 reverse=$reverse', (tester) async {
      await tester.pumpWidget(
        page(
          [
            const SizedBox(width: 50),
            VirtualList.builder(
              padding: const .directional(start: 11, end: 23, top: 7, bottom: 13),
              scrollCacheExtent: const .pixels(0),
              itemCount: 20,
              itemExtent: 40,
              itemBuilder: (_, i) => SizedBox(key: ValueKey(i)),
            ),
            const SizedBox(width: 400),
          ],
          padding: const .directional(start: 17, end: 29),
          spacing: 6,
          axis: .horizontal,
          direction: .rtl,
          reverse: reverse,
        ),
      );
      final scroll = state(tester);
      expect(scroll.maxScrollExtent, 46 + 50 + 12 + 34 + 800 + 400 - 300);
      final result = scroll.jumpToIndex(15);
      await tester.pump();
      expect(await result, isTrue);
      expect(scroll.offset, (reverse ? 29 + 23 : 17 + 11) + 50 + 6 + 600);
      expect(bounds(tester, const ValueKey(15)), Rect.fromLTWH(reverse ? 0 : 260, 7, 40, 480));
    });
  }

  testWidgets('段内留白只影响本段，离窗宽度、交叉平移和动态收缩共用内容坐标', (tester) async {
    Widget list(EdgeInsets padding) => page([
      VirtualList.builder(
        padding: padding,
        itemCount: 100,
        itemExtent: 40,
        itemBuilder: (_, i) => SizedBox(key: ValueKey(i), width: 600),
      ),
    ], cross: true);
    await tester.pumpWidget(list(const .fromLTRB(11, 13, 17, 19)));
    final scroll = state(tester);
    expect(scroll.dimensionsOf(.horizontal)!.max, 360);
    expect(scroll.maxScrollExtent, 3564);
    expect(bounds(tester, const ValueKey(0)), const Rect.fromLTWH(27, 29, 600, 40));
    await scroll.scrollTo(x: 360, y: 3564);
    await tester.pump();
    expect(bounds(tester, const ValueKey(99)).bottomRight, const Offset(267, 465));
    await tester.pumpWidget(list(.zero));
    expect(scroll.offset2D, const Offset(332, 3532));
    expect(bounds(tester, const ValueKey(99)).bottomRight, const Offset(284, 484));
  });

  testWidgets('常驻网格和按需瀑布流各自扣留白，空段的留白也参与混排间距', (tester) async {
    const card = ValueKey('card');
    await tester.pumpWidget(
      page(
        [
          const VirtualGrid(
            padding: .fromLTRB(10, 8, 20, 12),
            mainAxisExtent: 40,
            crossAxisCount: 2,
            children: [
              SizedBox(key: body),
              SizedBox(),
            ],
          ),
          const VirtualMasonry(padding: .symmetric(vertical: 4), crossAxisCount: 1, children: []),
          VirtualMasonry.builder(
            padding: const .all(10),
            crossAxisCount: 2,
            itemCount: 4,
            itemBuilder: (_, i) => SizedBox(key: i == 0 ? card : null, height: 50),
          ),
        ],
        spacing: 6,
        padding: .zero,
      ),
    );
    expect(bounds(tester, body), const Rect.fromLTWH(10, 8, 135, 40));
    expect(bounds(tester, card), const Rect.fromLTWH(10, 90, 140, 50));
  });

  testWidgets('同一视口动态缩小内边距并清空列表，两轴行程和位置一起收回', (tester) async {
    await tester.pumpWidget(page(const [large], cross: true));
    final scroll = state(tester);
    await scroll.scrollTo(x: 332, y: 432);
    await tester.pump();
    await tester.pumpWidget(page(const [large], cross: true, padding: const .fromLTRB(4, 6, 8, 10)));
    expect(state(tester), same(scroll));
    expect(scroll.offset2D, const Offset(312, 416));
    expect(bounds(tester, body).bottomRight, const Offset(292, 490));
    await tester.pumpWidget(page(const [], cross: true));
    expect(state(tester), same(scroll));
    expect(scroll.offset2D, Offset.zero);
    expect(scroll.dimensionsOf(.horizontal), (viewport: 300.0, min: 0.0, max: 0.0));
    expect(scroll.dimensionsOf(.vertical), (viewport: 500.0, min: 0.0, max: 0.0));
  });
}
