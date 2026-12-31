import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/div_test_api.dart';
import '../support/text_work.dart';

void main() {
  testWidgets('100 行文字首挂不分配选区适配器，移入可选文档后才登记', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(800, 4000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(BenchmarkProbe.reset);
    final key = GlobalKey();
    final first = Div(key: key, style: const .new(maxLines: 1), child: 'Ag');
    BenchmarkProbe.reset();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Column(
          children: [
            first,
            for (var i = 1; i < 100; i++) const Div(style: .new(maxLines: 1), child: 'Ag'),
          ],
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    expect(BenchmarkProbe.textLayerInstantiateCount, 100);
    expect(BenchmarkProbe.textPainterConfigureCount, 100);
    expect(BenchmarkProbe.textPainterInvalidationCount, 0, reason: '首个段落应一次带齐参数，而不是逐项作废空排版器');
    final rows = tester.renderObjectList<RenderDiv>(find.byType(Div));
    expect(rows, hasLength(100));
    expect(rows.map(TextWork.primaryLayouts), everyElement(1));
    expect(BenchmarkProbe.textInputCount, 100, reason: '同一帧的绘制复用布局输入');
    expect(BenchmarkProbe.textSelectionAdapterCount, 0);
    expect(BenchmarkProbe.plainSourceSpanCount, 0, reason: '文字已排版并绘制，无需预建另一份原始片段');
    final engine = render.content as TextEngine;
    expect(engine.widgetSpans, isEmpty);
    expect(engine.semanticsTextLabel, 'Ag');
    expect(BenchmarkProbe.plainSourceSpanCount, 0);
    final source = engine.structure;
    expect(source.span.toPlainText(), 'Ag');
    expect(engine.structure, same(source));
    expect(BenchmarkProbe.plainSourceSpanCount, 1);
    expect(selectionParticipantOf(render), isNull);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: SelectionArea(child: first),
      ),
    );
    expect(tester.renderObject<RenderDiv>(find.byKey(key)), same(render));
    final participant = selectionParticipantOf(render)!;
    expect(participant.selectionContent, same(engine.selectionContent), reason: '文档和显式查询必须共用同一份选区适配器');
    expect(BenchmarkProbe.textSelectionAdapterCount, 1);
  });

  testWidgets('普通换字保留文本环境，继承变化与图标切换仍同步', (tester) async {
    final key = GlobalKey();
    var environmentBuilds = 0;
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      previous?.call(element, builtOnce);
      if (element.widget.runtimeType.toString() == '_TextEnvironment') environmentBuilds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = previous);
    await tester.pumpWidget(TextWork.scene(key, text: 'first'));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = render.content as TextEngine;
    final painter = engine.painterForTest;
    final environment = find.byWidgetPredicate((widget) => widget.runtimeType.toString() == '_TextEnvironment');
    final configuration = tester.widget(environment);
    environmentBuilds = 0;
    for (final text in ['first', 'second', 'third']) {
      await tester.pumpWidget(TextWork.scene(key, text: text));
      expect(painter.text!.toPlainText(), text);
      expect(tester.widget(environment), same(configuration));
    }
    expect(environmentBuilds, 0, reason: '文字和相同样式更新不需要重新读取媒体参数及选区注册中心。');
    await tester.pumpWidget(TextWork.scene(key, text: 'scaled', scale: 2, bold: true));
    expect(engine.painterForTest, same(painter));
    expect(painter.textScaler.scale(10), 20);
    expect(painter.text!.style!.fontWeight, FontWeight.bold);
    expect(environmentBuilds, greaterThan(0), reason: '环境节点自身仍正常订阅 InheritedWidget。');
    await tester.pumpWidget(TextWork.scene(key, text: IconData(0x41), scale: 2, bold: true));
    expect(tester.widget(environment), isNot(same(configuration)));
    expect(painter.textScaler.scale(10), 10, reason: '图标不能沿用普通文字的缩放。');
    await tester.pumpWidget(TextWork.scene(key, text: 'restored', scale: 2, bold: true));
    expect(painter.textScaler.scale(10), 20);
    expect(painter.text!.style!.fontWeight, FontWeight.bold);
    expect(tester.takeException(), isNull);
  });

  testWidgets('稳定文本环境在 GlobalKey 换父后使用新缩放与粗体', (tester) async {
    final key = GlobalKey();
    final div = Div(key: key, style: Style(fontSize: 10), child: 'reparent');
    Widget scene(bool moved) => Directionality(
      textDirection: .ltr,
      child: Row(
        children: [
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1)),
            child: moved ? TestBox() : div,
          ),
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2), boldText: true),
            child: moved ? div : TestBox(),
          ),
        ],
      ),
    );
    await tester.pumpWidget(scene(false));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = render.content as TextEngine;
    await tester.pumpWidget(scene(true));
    expect(tester.renderObject(find.byKey(key)), same(render));
    expect(engine.painterForTest.textScaler.scale(10), 20);
    expect(engine.painterForTest.text!.style!.fontWeight, FontWeight.bold);
    expect(tester.takeException(), isNull);
  });

  test('纯字符串共用无占位结构，富文本仍提取真实 WidgetSpan', () {
    final first = TextContent.parse('Item - 999');
    final second = TextContent.parse('Item - 1000');
    expect(first.span.toPlainText(), 'Item - 999');
    expect(second.span.toPlainText(), 'Item - 1000');
    expect(identical(first.spans, second.spans), isTrue, reason: '普通字符串不必每次分配新的空占位表');
    final embedded = TestBox(width: 12, height: 8);
    final mixed = TextContent.parse(['before', embedded, 'after']);
    expect(mixed.spans, hasLength(1));
    expect(mixed.spans.single.child, same(embedded));
  });

  testWidgets('同宽和跨位数换字保留已解析样式，真实布局仍发生但不全量配置', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key, text: 'Item - 998'));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final painter = engine.painterForTest;
    final style = painter.text!.style;
    var width = painter.maxIntrinsicWidth;
    for (final value in ['Item - 999', 'Item - 1000', 'Item - 1001']) {
      final layouts = render.debugLayoutCount;
      final previousSpan = painter.text;
      BenchmarkProbe.reset();
      await tester.pumpWidget(TextWork.scene(key, text: value));
      expect(BenchmarkProbe.textPainterInvalidationCount, 1, reason: '换字由 Flutter 使旧段落失效，不应再手动失效一次');
      expect((render.content as TextEngine?), same(engine));
      expect(engine.painterForTest, same(painter));
      expect(painter.text, isNot(same(previousSpan)));
      expect(painter.text!.style, same(style));
      expect(painter.text!.toPlainText(), value);
      expect(render.debugLayoutCount, layouts + 1, reason: '换字必须实际排版，不能只保留上一段落');
      if (value == 'Item - 1000') {
        expect(painter.maxIntrinsicWidth, greaterThan(width));
      } else {
        expect(painter.maxIntrinsicWidth, width);
      }
      width = painter.maxIntrinsicWidth;
      final configurations = _count('textPainterConfigureCount');
      if (configurations != null) expect(configurations, 0);
      expect(tester.takeException(), isNull);
    }
  });

  final updates = <String, Widget Function(Key, String)>{
    'color': (key, text) => TextWork.scene(key, text: text, color: Color(0xff0055aa)),
    'fontSize': (key, text) => TextWork.scene(key, text: text, fontSize: 21),
    'locale': (key, text) => TextWork.scene(key, text: text, locale: Locale('ja')),
    'scaler': (key, text) => TextWork.scene(key, text: text, scale: 1.5),
    'bold': (key, text) => TextWork.scene(key, text: text, bold: true),
    'direction': (key, text) => TextWork.scene(key, text: text, rtl: true),
  };
  for (final update in updates.entries) {
    testWidgets('同帧换字及 ${update.key} 变化不能沿用过期主配置', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(TextWork.scene(key, text: 'original'));
      final render = tester.renderObject<RenderDiv>(find.byKey(key));
      final engine = (render.content as TextEngine?)!;
      final painter = engine.painterForTest;
      final layouts = render.debugLayoutCount;
      BenchmarkProbe.reset();
      await tester.pumpWidget(update.value(key, 'updated'));
      expect(engine.painterForTest, same(painter));
      expect(painter.text!.toPlainText(), 'updated');
      expect(render.debugLayoutCount, greaterThan(layouts));
      final configurations = _count('textPainterConfigureCount');
      if (configurations != null) expect(configurations, 1);
      switch (update.key) {
        case 'color':
          expect(painter.text!.style!.color, Color(0xff0055aa));
        case 'fontSize':
          expect(painter.text!.style!.fontSize, 21);
        case 'locale':
          expect(painter.locale, Locale('ja'));
        case 'scaler':
          expect(painter.textScaler.scale(10), 15);
        case 'bold':
          expect(painter.text!.style!.fontWeight, FontWeight.bold);
        case 'direction':
          expect(painter.textDirection, TextDirection.rtl);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('换字保留旧配置后，下一次布局仍按新输入重新配置', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key));
    final host = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = TextEngine(host);
    addTearDown(engine.dispose);
    engine.setPayload('first');
    engine.layoutContent(BoxConstraints(maxWidth: 240), TextWork.input(host));
    BenchmarkProbe.reset();
    engine.setPayload('second');
    engine.layoutContent(BoxConstraints(maxWidth: 240), (
      style: host.committedResolvedStyle,
      textDirection: host.committedResolvedStyle.inheritedBox.direction ?? TextDirection.ltr,
      textScaler: TextScaler.linear(2),
      locale: Locale('ja'),
      contentOrigin: Offset(20, 30),
      accessibility: (bold: true, lineHeight: null, letterSpacing: null, wordSpacing: null),
      strutStyle: null,
      textWidthBasis: TextWidthBasis.parent,
      textHeightBehavior: null,
    ));
    expect(engine.painterForTest.text!.toPlainText(), 'second');
    expect(engine.painterForTest.textScaler.scale(10), 20);
    expect(engine.painterForTest.locale, Locale('ja'));
    expect(engine.painterForTest.text!.style!.fontWeight, FontWeight.bold);
    final configurations = _count('textPainterConfigureCount');
    if (configurations != null) expect(configurations, 1);
  });

  testWidgets('空文本、富文本、占位子项与图标转换回退完整配置', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key, text: 'first'));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final painter = engine.painterForTest;
    for (final value in <Object>[
      '',
      'again',
      TextSpan(text: 'rich', style: flutter.TextStyle(fontSize: 19)),
      'plain',
      TextSpan(
        children: [
          WidgetSpan(child: TestBox(width: 12, height: 8)),
          TextSpan(text: 'inline'),
        ],
      ),
      'without placeholder',
      IconData(0x41),
      'restored',
    ]) {
      BenchmarkProbe.reset();
      await tester.pumpWidget(TextWork.scene(key, text: value));
      expect((render.content as TextEngine?), same(engine));
      expect(engine.painterForTest, same(painter));
      if (value is String) {
        expect(painter.text!.toPlainText(), value);
        expect(painter.text!.style!.fontSize, 14);
        expect(render.childCount, 0);
      } else if (value is InlineSpan) {
        expect(painter.text!.toPlainText(), value.toPlainText());
        expect(render.childCount, value is TextSpan && value.children != null ? 1 : 0);
      } else {
        expect(painter.text!.toPlainText(), 'A');
        expect(painter.text!.style!.fontSize, 24);
      }
      final configurations = _count('textPainterConfigureCount');
      if (configurations != null) expect(configurations, 1);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('等值富文本重建沿用已解析内容，不重新排版；内容不同仍完整更新', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key));
    final host = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = ObservedTextEngine(host);
    addTearDown(engine.dispose);
    // Text 每次构建都会新建一个等值的 TextSpan。
    TextSpan span(String text) => TextSpan(text: text, style: const flutter.TextStyle(fontSize: 19));
    engine.setPayload(span('rich'));
    engine.layoutContent(BoxConstraints(maxWidth: 240), TextWork.input(host));
    await tester.pump();
    expect(host.debugNeedsLayout, isFalse);

    BenchmarkProbe.reset();
    final equal = span('rich');
    engine.setPayload(equal);
    expect(engine.payload, same(equal), reason: '仍保留最新声明的载荷');
    expect(host.debugNeedsLayout, isFalse, reason: '等值内容不重新排版');
    engine.layoutContent(BoxConstraints(maxWidth: 240), TextWork.input(host));
    final configurations = _count('textPainterConfigureCount');
    if (configurations != null) expect(configurations, 0);

    engine.setPayload(span('changed'));
    expect(host.debugNeedsLayout, isTrue, reason: '内容不同仍完整更新');
    final selection = engine.selectionContent;
    expect(selection.selectionTextForRange(.new(start: 0, end: selection.selectionTextLength)), 'changed');
    engine.setPayload(TextSpan(text: 'changed', style: const flutter.TextStyle(fontSize: 20)));
    engine.layoutContent(BoxConstraints(maxWidth: 240), TextWork.input(host));
    expect(engine.painterForTest.text!.style!.fontSize, 20, reason: '样式不同同样视为换内容');
  });

  testWidgets('首次内容、空值与富文本资格变化仍重新确认选区归属', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key));
    final engine = ObservedTextEngine(tester.renderObject<RenderDiv>(find.byKey(key)));
    addTearDown(engine.dispose);
    for (final value in <Object?>['first', '', 'again', TextSpan(text: 'rich'), 'plain', null]) {
      engine.syncCalls = 0;
      engine.setPayload(value);
      expect(engine.syncCalls, 1, reason: '类型和空内容转换不能沿用旧的选择资格');
    }
  });

  testWidgets('文字右侧空白不创建选区缓存或原始片段，真正命中字形才取片段', (tester) async {
    final key = GlobalKey();
    BenchmarkProbe.reset();
    addTearDown(BenchmarkProbe.reset);
    await tester.pumpWidget(TextWork.scene(key, text: 'Ag'));
    final host = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = host.content as TextEngine;
    final glyph = engine.boxesForRange(0, 2).last.toRect().shift(engine.textPaintOrigin);
    final blank = Offset(host.size.width - 1, glyph.center.dy);
    expect(blank.dx, greaterThan(glyph.right));
    expect(engine.hitTestContent(.new(), blank), isFalse);
    expect(BenchmarkProbe.textSelectionAdapterCount, 0);
    expect(BenchmarkProbe.plainSourceSpanCount, 0);
    expect(engine.hitTestContent(.new(), glyph.center), isTrue);
    expect(BenchmarkProbe.plainSourceSpanCount, 1);
    expect(BenchmarkProbe.textSelectionAdapterCount, 0);
  });

  testWidgets('主文字布局后绘制不重复配置 painter，普通重画不重新排版', (tester) async {
    final key = GlobalKey();
    BenchmarkProbe.reset();
    await tester.pumpWidget(TextWork.scene(key, text: 'Item - 999'));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final painter = engine.painterForTest;
    final initial = _count('textPainterConfigureCount');
    if (initial != null) expect(initial, 1);
    final layouts = render.debugLayoutCount;
    final span = painter.text;
    render.markNeedsPaint();
    await tester.pump();
    expect((render.content as TextEngine?), same(engine));
    expect(engine.painterForTest, same(painter));
    expect(painter.text, same(span));
    expect(render.debugLayoutCount, layouts);
    if (initial != null) expect(_count('textPainterConfigureCount'), initial);
  });

  testWidgets('只改颜色刷新 painter，不能被 reposition 的新 input 掩盖', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key, text: 'unchanged', color: Color(0xffaa1100)));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final layouts = render.debugLayoutCount;
    BenchmarkProbe.reset();
    await tester.pumpWidget(TextWork.scene(key, text: 'unchanged', color: Color(0xff0055aa)));
    expect(render.debugLayoutCount, layouts);
    expect(engine.painterForTest.text!.style!.color, Color(0xff0055aa));
    final count = _count('textPainterConfigureCount');
    if (count != null) expect(count, 1);
    render.markNeedsPaint();
    await tester.pump();
    if (count != null) expect(_count('textPainterConfigureCount'), count);
  });

  testWidgets('主配置缓存正确响应字号、缩放、方向、locale 与系统粗体', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key, text: 'locale changes'));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final painter = engine.painterForTest;
    await tester.pumpWidget(
      TextWork.scene(key, text: 'locale changes', fontSize: 21, scale: 1.5, rtl: true, bold: true),
    );
    expect(engine.painterForTest, same(painter));
    expect(painter.text!.style!.fontSize, 21);
    expect(painter.text!.style!.fontWeight, FontWeight.bold);
    expect(painter.textDirection, TextDirection.rtl);
    expect(painter.textScaler.scale(10), 15);
    expect(painter.locale, Locale('zh', 'CN'));
    await tester.pumpWidget(TextWork.scene(key, text: 'restored', fontSize: 14));
    expect(painter.text!.toPlainText(), 'restored');
    expect(painter.text!.style!.fontSize, 14);
    expect(painter.textDirection, TextDirection.ltr);
    expect(painter.textScaler.scale(10), 10);
    expect(painter.locale, Locale('en', 'US'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dry painter 的另一套配置不污染主排版缓存', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key, text: 'Item - 1000'));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final painter = engine.painterForTest;
    final span = painter.text;
    final size = painter.size;
    BenchmarkProbe.reset();
    engine.computeDryMetrics(BoxConstraints(maxWidth: 75), (
      style: render.committedResolvedStyle,
      textDirection: render.committedResolvedStyle.inheritedBox.direction ?? TextDirection.ltr,
      textScaler: TextScaler.linear(2),
      locale: Locale('ja'),
      contentOrigin: Offset(20, 30),
      accessibility: (bold: true, lineHeight: null, letterSpacing: null, wordSpacing: null),
      strutStyle: null,
      textWidthBasis: TextWidthBasis.parent,
      textHeightBehavior: null,
    ));
    expect(painter.text, same(span));
    expect(painter.size, size);
    render.markNeedsPaint();
    await tester.pump();
    expect(painter.text, same(span));
    expect(painter.size, size);
    final count = _count('textPainterConfigureCount');
    if (count != null) expect(count, 0, reason: '只统计主 painter，dry 测量不能清空或覆盖主配置');
  });

  testWidgets('选择覆盖层与同宽换字、缩短范围继续通知并保持正确主配置', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    final changes = <String?>[];
    Widget scene(String text) => Directionality(
      textDirection: .ltr,
      child: TestFrame(
        alignment: .topLeft,
        child: SelectionArea(
          controller: controller,
          onSelectionChanged: changes.add,
          child: Div(
            key: key,
            style: Style(
              width: 240,
              height: 60,
              fontSize: 16,
              color: Color(0xff333333),
              onSelection: Style(color: Color(0xffffffff), bgColor: Color(0xff225588)),
            ),
            child: text,
          ),
        ),
      ),
    );
    await tester.pumpWidget(scene('aaaa'));
    await tester.pumpAndSettle();
    controller.selectAll();
    await tester.pump();
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = (render.content as TextEngine?)!;
    final painter = engine.painterForTest;
    expect(painter.text!.style!.color, Color(0xff333333));
    expect(BenchmarkProbe.selectionOverlayLayoutCount, greaterThan(0));
    BenchmarkProbe.reset();
    await tester.pumpWidget(scene('bbbb'));
    await tester.pump();
    expect(controller.text, 'bbbb');
    expect(changes.last, 'bbbb');
    expect((render.content as TextEngine?), same(engine));
    expect(engine.painterForTest, same(painter));
    expect(painter.text!.style!.color, Color(0xff333333));
    final sameWidthConfigurations = _count('textPainterConfigureCount');
    if (sameWidthConfigurations != null) expect(sameWidthConfigurations, 0);
    BenchmarkProbe.reset();
    await tester.pumpWidget(scene('z'));
    await tester.pump();
    expect(controller.text, 'z');
    expect(changes.last, 'z');
    expect(selectionParticipantOf(render)?.currentSelectionRange, TextRange(start: 0, end: 1));
    final shorterConfigurations = _count('textPainterConfigureCount');
    if (shorterConfigurations != null) expect(shorterConfigurations, 0);
    expect(tester.takeException(), isNull);
  });
}

int? _count(String name) => BenchmarkProbe.snapshot()[name];
