import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('默认只有分割线自身，不额外占位或构建子树', (tester) async {
    const divider = Divider();
    await tester.pumpWidget(Center(child: SizedBox(width: 120, child: divider)));
    final line = find.byWidget(divider);
    expect(tester.getSize(line), Size(120, 1));
    expect(tester.renderObject<RenderDiv>(line).childCount, 0);

    await tester.pumpWidget(Center(child: SizedBox(height: 80, child: Divider(vertical: true, thickness: 2))));
    expect(tester.getSize(find.byType(Divider)), Size(2, 80));
  });

  testWidgets('直接指定线条样式时保留粗细，不再叠加默认底色', (tester) async {
    await tester.pumpWidget(
      const Center(
        child: SizedBox(width: 120, child: Divider(thickness: 2, style: .new(opacity: .5))),
      ),
    );
    final line = find.byType(Divider);
    expect(tester.getSize(line), const Size(120, 2));
    expect(tester.renderObject<RenderDiv>(line).committedResolvedStyle.box.bgColor, isNull);
  });

  testWidgets('外层约束预留空间，缩进不改变线条粗细', (tester) async {
    for (final size in <double?>[null, 24]) {
      await tester.pumpWidget(
        Center(
          child: SizedBox(
            width: 120,
            height: size,
            child: const Padding(
              padding: .symmetric(horizontal: 10),
              child: Center(heightFactor: 1, child: Divider(thickness: 2)),
            ),
          ),
        ),
      );
      final divider = find.byType(Padding);
      final line = find.byType(Divider);
      expect(tester.getSize(divider), Size(120, size ?? 2));
      expect(tester.getSize(line), Size(100, 2));
      expect(tester.getCenter(line), tester.getCenter(divider));
    }
  });

  testWidgets('无外部约束时按内容撑开，横竖方向的内容均居中', (tester) async {
    final slot = SizedBox(width: 12, height: 8);
    for (final vertical in [false, true]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: .rtl,
          child: Center(
            child: SizedBox(
              width: vertical ? null : 120,
              height: vertical ? 120 : null,
              child: Divider(vertical: vertical, child: slot),
            ),
          ),
        ),
      );
      final divider = find.byType(Divider);
      expect(tester.getSize(divider), vertical ? Size(12, 120) : Size(120, 8));
      expect(tester.getCenter(find.byWidget(slot)), tester.getCenter(divider));
      final lines = find.byWidgetPredicate((widget) => widget is Div && widget.style?.bgColor != null);
      expect(lines, findsNWidgets(2));
      for (final line in [lines.first, lines.last]) {
        expect(tester.getSize(line), vertical ? Size(1, 56) : Size(54, 1));
      }
    }
  });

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
                style: .new(
                  padding: vertical ? .symmetric(vertical: 10) : .symmetric(horizontal: 10),
                  alignment: .center,
                ),
                thickness: 2,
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
          child: Center(child: Divider()),
        ),
      );
      final line = find.byType(Divider);
      expect(tester.getSize(line).height, 1);
      expect(tester.renderObject<RenderDiv>(line).committedResolvedStyle.box.bgColor, const Color(0x33000000));
    }
  });
}
