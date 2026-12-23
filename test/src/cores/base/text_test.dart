import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/div/text/engine.dart' show TextEngine;
import 'package:flutter_test/flutter_test.dart';

import '../selection/support/el_test_app.dart';

void main() {
  Widget host(Text child) => Directionality(textDirection: .ltr, child: child);

  TextPainter painter(WidgetTester tester) {
    final view = tester.renderObject<RenderDiv>(find.byType(Div));
    return (view.content as TextEngine).painterForTest;
  }

  testWidgets('普通对象和无样式的监听值由 Div 直接处理', (tester) async {
    final source = ValueNotifier<Object?>(42);
    addTearDown(source.dispose);
    await tester.pumpWidget(host(Text(source)));
    expect(tester.widget<Div>(find.byType(Div)).child, same(source));
    expect(painter(tester).text!.toPlainText(), '42');

    source.value = false;
    await tester.pump();
    expect(painter(tester).text!.toPlainText(), 'false');
  });

  testWidgets('带样式的监听值可切换数字、混排、独立组件和空内容', (tester) async {
    final source = ValueNotifier<Object?>(123);
    addTearDown(source.dispose);
    final badge = CustomPaint(key: UniqueKey(), size: Size(12, 10));
    final style = TextStyle(fontSize: 20);
    final locale = Locale('zh');
    await tester.pumpWidget(host(Text(source, style: style, locale: locale)));
    expect(painter(tester).text!.toPlainText(), '123');
    expect(painter(tester).text!.style?.fontSize, 20);
    expect(painter(tester).locale, locale);

    source.value = [
      '合计',
      [null, 42, TextSpan(text: '件'), badge],
    ];
    await tester.pump();
    expect(painter(tester).text!.toPlainText(), '合计42件\uFFFC');
    expect(find.byWidget(badge), findsOneWidget);

    source.value = badge;
    await tester.pump();
    expect(tester.widget<Div>(find.byType(Div)).child, same(badge));
    source.value = null;
    await tester.pump();
    expect(find.byWidget(badge), findsNothing);
    expect(tester.widget<Div>(find.byType(Div)).child, isNull);
  });

  testWidgets('直接传入 InlineSpan 和 rich 构造均保留内联样式', (tester) async {
    final span = TextSpan(text: '正文', style: TextStyle(fontSize: 18));
    final style = TextStyle(fontSize: 14);
    for (final text in [Text(span, style: style), Text.rich(span, style: style)]) {
      await tester.pumpWidget(host(text));
      final root = painter(tester).text!;
      expect(root.toPlainText(), '正文');
      expect(root.getSpanForPosition(TextPosition(offset: 0))?.style?.fontSize, 18);
    }
  });

  testWidgets('多层 Text 合并为一段，样式逐级继承且不影响后续文字', (tester) async {
    const red = Color(0xffd02020);
    const count = Text(
      42,
      style: TextStyle(color: red),
      locale: Locale('zh'),
      semanticsIdentifier: 'count',
    );
    const total = Text([
      [count],
      '件',
    ], style: TextStyle(fontWeight: .bold));
    await tester.pumpWidget(host(const Text(['共', total, '。'], style: TextStyle(fontSize: 20))));
    expect(find.byType(Text), findsOneWidget);
    final root = painter(tester).text!;
    expect(root.toPlainText(), '共42件。');
    TextSpan at(int offset) => root.getSpanForPosition(TextPosition(offset: offset))! as TextSpan;
    expect(at(1).style?.fontSize, 20);
    expect(at(1).style?.fontWeight, FontWeight.bold);
    expect(at(1).style?.color, red);
    expect(at(1).locale, const Locale('zh'));
    expect(at(1).semanticsIdentifier, 'count');
    expect(at(3).style?.color, isNot(red));
    expect(at(3).style?.fontWeight, FontWeight.bold);
    expect(at(4).style?.fontWeight, isNot(FontWeight.bold));
  });

  testWidgets('直接嵌套时外层控制换行，内层不单独截断', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Center(
          child: SizedBox(
            width: 80,
            child: Text(Text('abcdefgh', maxLines: 1, overflow: .ellipsis), style: TextStyle(fontSize: 20)),
          ),
        ),
      ),
    );
    final paragraph = painter(tester);
    expect(paragraph.computeLineMetrics(), hasLength(2));
    expect(paragraph.didExceedMaxLines, isFalse);
  });

  testWidgets('无样式的混排只为真实组件保留占位，选区跨过嵌套文字', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const badge = SizedBox(width: 8, height: 8);
    const body = Text([
      '前',
      Text([null, Text.rich(TextSpan(text: '中')), badge, Text('后')]),
      '。',
    ]);
    await tester.pumpWidget(
      ElTestApp(
        home: DocsSelection(controller: controller, child: body),
      ),
    );
    final view = tester.renderObject<RenderDiv>(find.byWidget(body));
    final content = view.content! as TextEngine;
    expect(content.structure.span.toPlainText(), '前中\uFFFC后。');
    expect(content.structure.spans.single.child, same(badge));
    expect(find.byWidget(badge), findsOneWidget);
    controller.selectAll();
    expect(controller.text, '前中后。');
  });

  testWidgets('嵌套的动态文字独立更新，替换后不再影响正文', (tester) async {
    final count = ValueNotifier(1);
    addTearDown(count.dispose);
    final live = Text(count);
    final total = Text([live, '件']);
    await tester.pumpWidget(host(Text(['共', total])));
    count.value = 2;
    await tester.pump();
    final view = tester.renderObject<RenderDiv>(find.byWidget(live));
    expect((view.content as TextEngine).painterForTest.text!.toPlainText(), '2');
    await tester.pumpWidget(host(const Text('空')));
    count.value = 3;
    await tester.pump();
    expect(painter(tester).text!.toPlainText(), '空');
  });
}
