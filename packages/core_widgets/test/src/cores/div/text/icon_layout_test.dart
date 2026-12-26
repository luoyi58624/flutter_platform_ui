import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/div_test_api.dart';

Widget _host(Widget child, {double extent = 20, TextDirection direction = .ltr}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(2)),
    child: Div(
      style: Style(iconSize: extent, alignment: .topLeft),
      child: child,
    ),
  ),
);

void main() {
  testWidgets('混排方向字形由 Div 自绘，按基线占位且只在 RTL 下镜像', (tester) async {
    final arrow = IconData(0x41, fontFamily: 'Ahem', matchTextDirection: true);
    final color = Color(0xff123456);
    final body = Div(
      style: Style(iconColor: color, fontWeight: .bold, fontVariationSettings: [FontVariation.weight(700)]),
      child: ['a', arrow, 'b'],
    );
    for (final direction in [TextDirection.ltr, TextDirection.rtl, TextDirection.ltr]) {
      await tester.pumpWidget(_host(body, direction: direction));
      final paragraph = tester.renderObject<RenderDiv>(find.byWidget(body)).content as TextEngine;
      final span = paragraph.structure.spans.single;
      expect(span.alignment, PlaceholderAlignment.baseline);
      expect(span.baseline, TextBaseline.alphabetic);
      expect(paragraph.painterForTest.inlinePlaceholderBoxes!.single.toRect().size, Size.square(20));
      final render = tester.renderObject<RenderDiv>(find.byWidget(span.child));
      final glyph = render.content as TextEngine;
      expect(glyph.rawChild, same(arrow));
      final style = glyph.painterForTest.text!.style!;
      expect(style.color, color);
      expect(style.fontWeight, FontWeight.normal);
      expect(style.fontVariations, isEmpty);
      final mirror = paints..scale(x: -1, y: 1);
      expect(render, direction == TextDirection.rtl ? mirror : isNot(mirror));
      expect(find.byType(Icon), findsNothing);
    }
  });

  testWidgets('混排的独立图标使用正方形布局，不受文本字号和缩放影响', (tester) async {
    final key = GlobalKey();
    final icon = IconData(0x41, fontFamily: 'Ahem');
    final content = Div(child: icon);
    for (final extent in [20.0, 30.0]) {
      await tester.pumpWidget(
        _host(
          Div(
            key: key,
            style: Style(fontSize: 80, lineHeight: 3, letterSpacing: 14),
            child: [WidgetSpan(child: content)],
          ),
          extent: extent,
        ),
      );
      await tester.pumpAndSettle();
      final glyph = find.byWidget(content);
      expect(glyph, findsOneWidget);
      final render = tester.renderObject<RenderDiv>(glyph);
      expect(render.size, Size.square(extent));
      expect(render.getDryLayout(BoxConstraints()), Size.square(extent));
      expect(render.getMinIntrinsicHeight(100), extent);
      final style = (((render.content as TextEngine?)?.painterForTest.text) as TextSpan).style!;
      expect(style.letterSpacing, isNull);
      expect(style.height, 1);
    }
  });

  testWidgets('图标继承状态尺寸与颜色，紧约束测量一致', (tester) async {
    final iconKey = GlobalKey();
    for (final selected in [false, true]) {
      await tester.pumpWidget(
        _host(
          Div(
            style: Style(iconSize: selected ? 32 : 20, iconColor: selected ? Color(0xff12ac75) : null),
            child: Div(
              key: iconKey,
              child: IconData(0x41, fontFamily: 'Ahem'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final render = tester.renderObject<RenderDiv>(find.byKey(iconKey));
      expect(render.size, Size.square(selected ? 32 : 20));
      if (selected) {
        expect((((render.content as TextEngine?)?.painterForTest.text) as TextSpan).style!.color, Color(0xff12ac75));
      }
    }
    await tester.pumpWidget(
      _host(
        Div(
          style: Style(width: 12, height: 10),
          child: Div(
            key: iconKey,
            child: IconData(0x41, fontFamily: 'Ahem'),
          ),
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(iconKey));
    expect(render.size, Size(12, 10));
    expect(render.getDryLayout(BoxConstraints.tight(Size(12, 10))), Size(12, 10));
  });
}
