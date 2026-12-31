import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

class _LargeLensComponents extends Components {
  const _LargeLensComponents();

  @override
  SelectionStyle get selectionStyle => const _LargeLens();
}

class _LargeLens extends SelectionStyle {
  const _LargeLens();

  @override
  Size get magnifierSize => const Size(120, 60);
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android, TargetPlatform.fuchsia]) {
    testWidgets('平台构建函数将尺寸、采样偏移和透明度直接传给 RawMagnifier', (tester) async {
      const style = SelectionStyle();
      const offset = Offset(40, 2);
      await tester.pumpWidget(
        Center(
          child: Builder(
            builder: (context) =>
                style.magnifierBuilder!(context, size: style.magnifierSize, focalPointOffset: offset, opacity: .6),
          ),
        ),
      );
      final lens = find.byType(RawMagnifier);
      final raw = tester.widget<RawMagnifier>(lens);
      final ios = platform == TargetPlatform.iOS;
      expect(raw.size, ios ? const Size(80, 47.5) : const Size(100, 48));
      expect(tester.getSize(lens), raw.size);
      expect(raw.focalPointOffset, offset);
      expect(raw.magnificationScale, ios ? 1 : 1.25);
      expect(raw.clipBehavior, ios ? Clip.none : Clip.hardEdge);
      expect(raw.decoration.shape, ios ? isA<RoundedRectangleBorder>() : isA<StadiumBorder>());
      expect(raw.decoration.opacity, .6);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('只覆写尺寸时，贴左边缘拖选仍采样手指所在的文字', (tester) async {
    Components.instance = const _LargeLensComponents();
    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Overlay.wrap(
            child: Div(
              style: Style(alignment: Alignment.centerLeft),
              child: DocsSelection(
                child: Div(
                  style: Style(fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
                  child: 'hello world again',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final start = tester.getTopLeft(find.byType(DocsSelection)) + const Offset(10, 10);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 600));
    final finger = start + const Offset(24, 0);
    await gesture.moveTo(finger);
    await tester.pumpAndSettle();
    final lens = find.byType(RawMagnifier);
    final rect = tester.getRect(lens);
    final raw = tester.widget<RawMagnifier>(lens);
    expect(rect.size, const Size(120, 60));
    expect(raw.size, rect.size);
    expect(rect.left, 0);
    expect(rect.center.dx + raw.focalPointOffset.dx, closeTo(finger.dx, .01));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('桌面触摸默认使用胶囊镜框，也能显式调用两种平台构建函数', (tester) async {
    expect(const SelectionStyle().magnifierBuilder, buildAndroidMagnifier);
    for (final builder in [buildAndroidMagnifier, buildIosMagnifier]) {
      await tester.pumpWidget(
        Center(
          child: Builder(
            builder: (context) => builder(context, size: const Size(96, 40), focalPointOffset: Offset.zero, opacity: 1),
          ),
        ),
      );
      final raw = tester.widget<RawMagnifier>(find.byType(RawMagnifier));
      expect(raw.size, const Size(96, 40));
      expect(raw.magnificationScale, builder == buildAndroidMagnifier ? 1.25 : 1);
    }
  }, variant: TargetPlatformVariant.desktop());
}
