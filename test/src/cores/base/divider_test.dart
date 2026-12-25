import 'package:flutter_test/flutter_test.dart';

import '../../../support/ui.dart';

void main() {
  testWidgets('横竖分割线扣除缩进、内容与间距后两段等长，显式颜色优先', (tester) async {
    final color = Color(0xff336699);
    final slot = SizedBox.square(dimension: 8);
    final lines = find.byWidgetPredicate((widget) => widget is Div && widget.style?.bgColor == color);
    for (final vertical in [false, true]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Center(
            child: Div(
              style: Style(width: 120, height: 120, vars: {Tokens.dividerColor: Color(0xff112233)}),
              child: Divider(
                vertical: vertical,
                size: 120,
                thickness: 2,
                indent: 10,
                gap: 6,
                color: color,
                child: slot,
              ),
            ),
          ),
        ),
      );
      expect(lines, findsNWidgets(2));
      expect(tester.getCenter(find.byWidget(slot)), tester.getCenter(find.byType(Divider)));
      final size = vertical ? Size(2, 40) : Size(40, 2);
      expect(tester.getSize(lines.first), size);
      expect(tester.getSize(lines.last), size);
    }
  });

  testWidgets('独立分割线不因祖先的主题切换改变默认颜色', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: ThemeModeData(brightness: brightness),
          child: Center(child: Divider.line()),
        ),
      );
      final line = find.byType(Divider);
      expect(tester.getSize(line).height, 1);
      expect(tester.renderObject<RenderDiv>(line).committedResolvedStyle.box.bgColor, const Color(0x33000000));
    }
  });
}
