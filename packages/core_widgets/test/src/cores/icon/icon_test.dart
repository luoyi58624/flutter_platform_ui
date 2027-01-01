import 'dart:async';

import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivBinding;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/icon/engine.dart' show IconEngine;
import 'package:core_widgets/src/cores/div/text/engine.dart' show TextEngine;
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  const glyph = IconData(0x41, fontFamily: 'Ahem');
  const source = '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9" fill="currentColor"/></svg>';

  Widget host(Widget child, {double scale = 1, TextDirection direction = .ltr}) => MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  );

  TextEngine engine(WidgetTester tester) => tester.renderObject<RenderDiv>(find.byType(Text)).content as TextEngine;

  testWidgets('Iconify 合并同名并发请求，重新挂载后复用自定义加载器的缓存', (tester) async {
    final response = Completer<String>();
    final requests = <String>[];
    Future<String> load(String name) {
      requests.add(name);
      return response.future;
    }

    final small = Icon.iconify(' test:shared ', size: 16, loader: load);
    final large = Icon.iconify('test:shared', size: 32, loader: load);
    await tester.pumpWidget(host(Row(children: [small, large])));
    expect(requests, ['test:shared']);
    response.complete(source);
    await tester.pump();

    IconEngine iconEngine(Icon icon) => tester.renderObject<RenderDiv>(find.byWidget(icon)).content as IconEngine;
    final picture = iconEngine(small).pictureForTest;
    expect(picture, isNotNull);
    expect(iconEngine(large).pictureForTest, same(picture));
    await tester.pumpWidget(host(const SizedBox.shrink()));
    await tester.pumpWidget(host(small));
    expect(iconEngine(small).pictureForTest, same(picture));
    expect(requests, ['test:shared']);
  });

  testWidgets('Div 只在混排时展开普通字形，保留带 key 的图标、空占位和显式 WidgetSpan', (tester) async {
    final glyphIcon = Icon(glyph, size: 16);
    final keyed = Icon(glyph, size: 16, key: UniqueKey());
    final empty = Icon(null, size: 16);
    final box = SizedBox.square(dimension: 16);
    final body = Div(
      child: [
        glyphIcon,
        keyed,
        empty,
        WidgetSpan(child: box),
      ],
    );
    await tester.pumpWidget(host(body, scale: 2));
    final text = tester.renderObject<RenderDiv>(find.byWidget(body)).content as TextEngine;
    expect(find.byWidget(glyphIcon), findsNothing);
    expect(text.structure.spans.map((span) => span.child), [keyed, empty, box]);
    expect(text.structure.spans.first.alignment, PlaceholderAlignment.baseline);
    expect(text.structure.spans[1].alignment, PlaceholderAlignment.middle);
    final boxes = text.painterForTest.inlinePlaceholderBoxes!;
    expect(boxes.map((box) => box.toRect().width), [16, 16, 32]);

    await tester.pumpWidget(host(Div(child: glyphIcon)));
    expect(find.byWidget(glyphIcon), findsOneWidget);
  });

  testWidgets('直接嵌套的 Icon 在字体和矢量之间切换，只有矢量挂载行内子节点', (tester) async {
    for (final vector in [false, true, false]) {
      await tester.pumpWidget(host(Text(vector ? Icon.svg(source, size: 18) : Icon(glyph, size: 18))));
      expect(find.byType(Icon), vector ? findsOneWidget : findsNothing);
      expect(engine(tester).structure.spans, hasLength(vector ? 1 : 0));
    }
  });

  testWidgets('字体图标和 IconData 直接参与同一段落排版，继承图标通道而非正文粗体', (tester) async {
    final body = Text([
      '甲',
      Text([Icon(glyph), '乙'], style: Style(fontWeight: .bold)),
      glyph,
      Icon(
        glyph,
        size: 13,
        color: const .new(0xff123456),
        style: const .new(fontVariationSettings: [.weight(500)]),
      ),
    ]);
    for (final size in [18.0, 26.0]) {
      final color = size == 18 ? Color(0xff345678) : Color(0xffabcdef);
      await tester.pumpWidget(
        host(
          Div(
            style: Style(iconSize: size, iconColor: color),
            child: body,
          ),
        ),
      );
      final text = engine(tester);
      expect(find.byType(Icon), findsNothing);
      expect(text.structure.spans, isEmpty);
      final painter = text.painterForTest;
      expect(painter.computeLineMetrics(), hasLength(1));
      TextSpan at(int i) => painter.text!.getSpanForPosition(TextPosition(offset: i))! as TextSpan;
      for (final i in [1, 3]) {
        final icon = at(i);
        expect(icon.text, 'A');
        expect(icon.style!.fontFamily, 'Ahem');
        expect(icon.style!.fontSize, size);
        expect(icon.style!.color, color);
        expect(icon.style!.fontWeight, FontWeight.normal);
      }
      expect(at(4).style!.fontSize, 13);
      expect(at(4).style!.color, Color(0xff123456));
      expect(at(4).style!.fontVariations, [FontVariation.weight(500)]);
    }
  });

  testWidgets('复制和语义不包含图标字符，补充平面字形之后的文字保留正确偏移', (tester) async {
    final selection = SelectionController();
    addTearDown(selection.dispose);
    final body = Text(['甲', Icon(IconData(0x10001)), '乙', glyph, '丙']);
    await tester.pumpWidget(
      ElTestApp(
        home: SelectionArea(controller: selection, child: body),
      ),
    );
    final text = engine(tester);
    expect(text.semanticsTextLabel, '甲乙丙');
    expect(text.selectionContent.selectionTextLength, 6);
    expect(text.selectionContent.selectionTextForRange(.new(start: 0, end: 6)), '甲乙丙');
    expect(text.selectionContent.selectionTextForRange(.new(start: 3, end: 4)), '乙');
    expect(text.selectionContent.captureSelectionText().textForRange(TextRange(start: 2, end: 6)), '乙丙');
    selection.selectAll();
    await tester.pump();
    expect(selection.text, '甲乙丙');
  });

  testWidgets('行内字体图标可独立选择是否随系统字号缩放', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        host(Text([Icon(glyph, size: 16), Icon(glyph, size: 16, applyTextScaling: true)]), scale: scale),
      );
      final painter = engine(tester).painterForTest;
      double width(int i) =>
          painter.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1)).single.toRect().width;
      expect(width(0), 16);
      expect(width(1), 16 * scale);
    }
  });

  testWidgets('高行距混排的 SVG 和 Iconify 自动居中，显式 WidgetSpan 保持原对齐', (tester) async {
    final svg = Icon.svg(source, size: 18);
    final remote = Icon.iconify('test:clock', size: 18, loader: (_) async => source);
    await tester.pumpWidget(
      host(
        Text([
          '本周六在',
          Text([svg, '东湖绿道'], style: Style(fontWeight: .bold)),
          remote,
          '08:30',
          WidgetSpan(alignment: .middle, child: SizedBox.square(dimension: 18)),
          WidgetSpan(alignment: .top, child: SizedBox.square(dimension: 18)),
        ], style: Style(fontSize: 17, lineHeight: 1.8)),
      ),
    );
    final text = engine(tester);
    final boxes = text.painterForTest.inlinePlaceholderBoxes!;
    expect(boxes, hasLength(4));
    expect(boxes[0].top, boxes[2].top);
    expect(boxes[1].top, boxes[2].top);
    expect(text.structure.spans.last.alignment, PlaceholderAlignment.top);
    expect(boxes[3].top, isNot(boxes[2].top));
    expect(tester.getCenter(find.byWidget(svg)).dy, tester.getCenter(find.byWidget(remote)).dy);
  });

  testWidgets('独立图标是同一个 Div，字体和矢量切换时同步尺寸、方向与缩放', (tester) async {
    final key = GlobalKey();
    final Div font = Icon(glyph, key: key, size: 16, applyTextScaling: true);
    final Div svg = Icon.svg(source, key: key, size: 16, matchTextDirection: true, applyTextScaling: true);
    final icon = find.byKey(key);
    await tester.pumpWidget(host(font, scale: 2));
    final render = tester.renderObject<RenderDiv>(icon);
    expect(render.size, Size.square(32));
    expect(render.content, isA<TextEngine>());
    expect(find.byType(Div), findsNothing);
    await tester.pumpWidget(host(svg));
    expect(tester.renderObject(icon), same(render));
    expect(render.size, Size.square(16));
    await tester.pumpWidget(host(svg, scale: 2, direction: .rtl));
    expect(render.size, Size.square(32));
    expect((render.content as IconEngine).mirroredForTest, isTrue);
    await tester.pumpWidget(host(font));
    expect(render.content, isA<TextEngine>());
    expect(render.size, Size.square(16));
  });

  testWidgets('镜像、独立样式和矢量图标保留节点，行内缩放不会叠加', (tester) async {
    final fixed = Icon.svg(source, size: 18);
    final scaled = Icon.svg(source, size: 18, applyTextScaling: true);
    final mirrored = Icon(IconData(0x41, matchTextDirection: true), size: 16);
    final boxed = Icon(glyph, style: Style(padding: EdgeInsets.all(3)));
    await tester.pumpWidget(host(Text([fixed, scaled, mirrored, boxed]), scale: 2, direction: .rtl));
    expect(find.byType(Icon), findsNWidgets(4));
    expect(engine(tester).structure.spans.last.alignment, PlaceholderAlignment.baseline);
    final boxes = engine(tester).painterForTest.inlinePlaceholderBoxes!;
    for (final (i, size) in [18.0, 36.0, 16.0].indexed) {
      final rect = boxes[i].toRect();
      expect(rect.width, closeTo(size, .001));
      expect(rect.height, closeTo(size, .001));
    }
  });
}
