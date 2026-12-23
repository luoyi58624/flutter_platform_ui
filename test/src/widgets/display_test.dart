import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Center(child: child),
  );

  testWidgets('徽章切换位数、圆点和显隐不改变宿主尺寸与状态', (tester) async {
    final color = Color(0xffbc3456);
    final child = StatefulBuilder(builder: (_, _) => SizedBox.square(dimension: 32));
    final mark = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == color);
    Future<void> show(int value, {bool hidden = false, bool dot = false}) => tester.pumpWidget(
      host(Badge(bgColor: color, value: value, hidden: hidden, isDot: dot, showZero: false, child: child)),
    );

    await show(1);
    final state = tester.state(find.byWidget(child));
    final start = tester.getTopLeft(mark);
    await show(100);
    expect(tester.widget<Div>(mark).child, '99+');
    expect(tester.getTopLeft(mark), start);
    expect(tester.getSize(find.byType(Badge)), Size.square(32));
    await show(0);
    expect(mark, findsNothing);
    await show(0, dot: true);
    expect(tester.getSize(mark), Size.square(8));
    await show(1, hidden: true);
    expect(mark, findsNothing);
    expect(tester.state(find.byWidget(child)), same(state));
  });

  testWidgets('骨架屏加载时排除正文焦点并暂停动画，恢复后保留原状态', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final child = StatefulBuilder(
      builder: (_, _) => Focus(focusNode: focus, child: Text('正文')),
    );
    final body = find.byWidget(child, skipOffstage: false);
    Future<void> show(bool loading) => tester.pumpWidget(host(Skeleton(loading: loading, child: child)));

    await show(false);
    final state = tester.state(body);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    await show(true);
    await tester.pump();
    expect(find.byWidget(child), findsNothing);
    expect(focus.hasFocus, isFalse);
    expect(TickerMode.valuesOf(tester.element(body)).enabled, isFalse);
    await show(false);
    expect(tester.state(body), same(state));
    expect(TickerMode.valuesOf(tester.element(body)).enabled, isTrue);
  });

  testWidgets('骨架屏按局部背景色生成占位，限制行数并支持头像', (tester) async {
    final rows = find.byWidgetPredicate((w) => w is Div && w.style?.height == 13);
    for (final (count, expected) in <(num, int)>[(2.9, 2), (double.nan, 3), (-1, 1), (double.infinity, 10)]) {
      final bg = Color(expected.isEven ? 0xffeeeeee : 0xff333333);
      await tester.pumpWidget(
        host(
          Skeleton(
            rows: count,
            avatar: true,
            style: Style(vars: {Tokens.currentBgColor: bg}),
          ),
        ),
      );
      expect(rows, findsNWidgets(expected));
      expect(tester.widget<Div>(rows.first).style!.bgColor, bg.deepen(8));
      expect(find.byWidgetPredicate((w) => w is Div && w.style?.height == 42), findsOneWidget);
    }
    await tester.pumpWidget(SizedBox.shrink());
  });

  testWidgets('水印覆盖正文但不拦截点击，相同内容不重绘，清空后移除画笔', (tester) async {
    var taps = 0;
    final child = Div(
      style: Style(width: 240, height: 120),
      event: Event(onTap: (_) => taps++),
    );
    final paint = find.descendant(of: find.byType(Watermark), matching: find.byType(CustomPaint));
    Future<CustomPainter?> show(Object? content) async {
      await tester.pumpWidget(host(Watermark(content: content, child: child)));
      return tester.widget<CustomPaint>(paint).foregroundPainter;
    }

    final first = (await show(['内部资料', '仅供参考']))!;
    expect(tester.getSize(paint), Size(240, 120));
    await tester.tap(find.byWidget(child));
    await tester.pump();
    expect(taps, 1);
    expect((await show(['内部资料', '仅供参考']))!.shouldRepaint(first), isFalse);
    expect((await show('更新'))!.shouldRepaint(first), isTrue);
    expect(await show(null), isNull);
  });
}
