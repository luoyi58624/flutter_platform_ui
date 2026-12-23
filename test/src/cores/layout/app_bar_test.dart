import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const content = SizedBox(height: 36);
  const padding = EdgeInsets.only(top: 24, bottom: 12);
  final region = find.byType(AnnotatedRegion<SystemUiOverlayStyle>);

  Widget page(AppBar bar, {Style? style, Brightness brightness = .light}) => Directionality(
    textDirection: .ltr,
    child: MediaQuery(
      data: MediaQueryData(padding: padding, viewPadding: padding, platformBrightness: brightness),
      child: Scaffold(style: style, appBar: bar),
    ),
  );

  testWidgets('顶栏按内容高度布局，只消费顶部安全区，透明背景沿用页面明暗', (tester) async {
    await tester.pumpWidget(
      page(
        const AppBar(child: content),
        style: const Style(bgColor: Color(0xff181818)),
      ),
    );
    final child = find.byWidget(content);
    expect(tester.getRect(find.byType(AppBar)).height, 60);
    expect(tester.getTopLeft(child).dy, 24);
    expect(MediaQuery.paddingOf(tester.element(child)), const EdgeInsets.only(bottom: 12));
    final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
    expect(overlay.statusBarIconBrightness, Brightness.light);
    expect(overlay.statusBarBrightness, Brightness.dark);

    await tester.pumpWidget(page(const AppBar(ignoreStatusBar: true, child: content)));
    expect(region, findsNothing);
    expect(tester.getRect(find.byType(AppBar)).height, 36);
    expect(tester.getTopLeft(child).dy, 0);
    expect(MediaQuery.paddingOf(tester.element(child)), padding);
  });

  testWidgets('按半透明顶栏与页面叠加后的颜色决定状态栏图标明暗', (tester) async {
    const bar = AppBar(
      style: Style(bgColor: Color(0x22000000)),
      child: content,
    );
    for (final background in [const Color(0xffffffff), const Color(0xff000000)]) {
      await tester.pumpWidget(page(bar, style: Style(bgColor: background)));
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      expect(overlay.statusBarIconBrightness, background.isDark ? Brightness.light : Brightness.dark);
    }
  });

  testWidgets('合并局部栏高和暗色变体后再计算安全区，状态栏图标与实际背景对比', (tester) async {
    const light = Color(0xffffffff);
    const dark = Color(0xff181818);
    const pageStyle = Style(
      vars: {
        AppBar.$style: Style(
          height: 40,
          bgColor: light,
          onDark: Style(height: 48, bgColor: dark),
        ),
      },
    );
    const bar = AppBar(style: Style(height: 44), child: content);
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(page(bar, style: pageStyle, brightness: brightness));
      final isDark = brightness == Brightness.dark;
      expect(tester.getSize(find.byType(AppBar)).height, (isDark ? 48 : 44) + 24);
      expect(Div.of(tester.element(find.byWidget(content))).currentBgColor, isDark ? dark : light);
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      expect(overlay.statusBarIconBrightness, isDark ? Brightness.light : Brightness.dark);
      expect(overlay.statusBarBrightness, brightness);
    }
  });
}
