import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

class _CustomStyle extends MagnifierStyle {
  const _CustomStyle();

  @override
  Size get size => const Size(42, 24);

  @override
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity}) {
    expect(focalPointOffset, const Offset(4, 5));
    expect(opacity, .8);
    return const Div(
      key: ValueKey('custom-frame'),
      style: Style(bgColor: Color(0xff002255)),
    );
  }
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android, TargetPlatform.fuchsia]) {
    testWidgets('独立放大镜默认采用平台镜框，通过 key 更新采样点后可切回声明值', (tester) async {
      final key = GlobalKey<MagnifierState>();
      Widget lens(Offset offset) => Center(
        child: Magnifier(key: key, focalPointOffset: offset, opacity: .6),
      );
      await tester.pumpWidget(lens(Offset.zero));
      RawMagnifier raw() => tester.widget<RawMagnifier>(find.byType(RawMagnifier));
      final ios = platform == TargetPlatform.iOS;
      expect(
        Magnifier.defaultStyle,
        same(ios ? const MaterialMagnifierStyle.ios() : const MaterialMagnifierStyle.android()),
      );
      expect(raw().size, ios ? const Size(80, 47.5) : const Size(100, 48));
      expect(tester.getSize(find.byType(Magnifier)), raw().size);
      expect(raw().magnificationScale, ios ? 1 : 1.25);
      expect(raw().decoration.shape, ios ? isA<RoundedRectangleBorder>() : isA<StadiumBorder>());
      expect(raw().decoration.opacity, .6);
      key.currentState!.sampleAt(const Offset(40, 2));
      await tester.pump();
      expect(raw().focalPointOffset, const Offset(40, 2));
      await tester.pumpWidget(lens(const Offset(9, 20)));
      expect(raw().focalPointOffset, const Offset(9, 20));
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('桌面端默认不提供镜框', (tester) async {
    await tester.pumpWidget(const Center(child: Magnifier()));
    expect(find.byType(RawMagnifier), findsNothing);
    expect(tester.getSize(find.byType(Magnifier)), Size.zero);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('自定义镜框优先于平台默认值，接收相对采样点和透明度', (tester) async {
    await tester.pumpWidget(
      const Center(
        child: Magnifier(style: _CustomStyle(), focalPointOffset: Offset(4, 5), opacity: .8),
      ),
    );
    expect(tester.getSize(find.byKey(const ValueKey('custom-frame'))), const Size(42, 24));
    expect(find.byType(RawMagnifier), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
