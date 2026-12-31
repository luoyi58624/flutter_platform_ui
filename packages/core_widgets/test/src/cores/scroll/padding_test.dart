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
            VirtualPadding(
              padding: const .only(top: 4, bottom: 6),
              child: VirtualList.builder(
                itemCount: 10,
                itemExtent: 40,
                itemBuilder: (_, index) => SizedBox(key: ValueKey(index)),
              ),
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
