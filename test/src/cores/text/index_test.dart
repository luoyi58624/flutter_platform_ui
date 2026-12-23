import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/div/text/engine.dart' show TextEngine;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(ElText child) =>
      Directionality(textDirection: .ltr, child: child);

  ElTextPainter painter(WidgetTester tester) {
    final view = tester.renderObject<ElRenderView>(find.byType(ElView));
    return (view.content as TextEngine).painterForTest;
  }

  testWidgets('普通对象和无样式的监听值由 ElView 直接处理', (tester) async {
    final source = ValueNotifier<Object?>(42);
    addTearDown(source.dispose);
    await tester.pumpWidget(host(ElText(source)));
    expect(tester.widget<ElView>(find.byType(ElView)).child, same(source));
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
    await tester.pumpWidget(host(ElText(source, style: style, locale: locale)));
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
    expect(tester.widget<ElView>(find.byType(ElView)).child, same(badge));
    source.value = null;
    await tester.pump();
    expect(find.byWidget(badge), findsNothing);
    expect(tester.widget<ElView>(find.byType(ElView)).child, isNull);
  });

  testWidgets('直接传入 InlineSpan 和 rich 构造均保留内联样式', (tester) async {
    final span = TextSpan(text: '正文', style: TextStyle(fontSize: 18));
    final style = TextStyle(fontSize: 14);
    for (final text in [
      ElText(span, style: style),
      ElText.rich(span, style: style),
    ]) {
      await tester.pumpWidget(host(text));
      final root = painter(tester).text!;
      expect(root.toPlainText(), '正文');
      expect(
        root.getSpanForPosition(TextPosition(offset: 0))?.style?.fontSize,
        18,
      );
    }
  });
}
