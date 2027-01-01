import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/components/form/input/index.dart' show InputAppearance;
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  const base = Color(0xff17161f);
  const card = Color(0xaa4a485c);
  const message = '请核对收件邮箱与客户账户是否一致，再次提交以继续使用该账户。';
  final frame = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
  Finder text(String s) => find.byWidgetPredicate((w) => w is Div && w.child == s);

  double contrast(Color ink, Color surface) {
    final a = Color.alphaBlend(ink, surface).computeLuminance() + .05;
    final b = surface.computeLuminance() + .05;
    return a < b ? b / a : a / b;
  }

  Widget page({bool filled = false, String? error, Color? token, Style? errorStyle, Style? style}) =>
      AndroidTestHost.build(
        MediaQuery(
          data: const MediaQueryData(size: Size(320, 760), textScaler: TextScaler.linear(1.5)),
          child: Div(
            style: .new(width: 284, bgColor: base, vars: {Tokens.currentBgColor: base, ThemeType.error: ?token}),
            child: Card(
              style: const .new(
                vars: {Tokens.card: AndroidCardThemeData(variant: .flat)},
                bgColor: card,
              ),
              child: Padding(
                padding: const .all(12),
                child: Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .stretch,
                  children: [
                    FormItem(
                      label: '客户邮箱',
                      labelPosition: .top,
                      required: true,
                      error: error,
                      style: .new(vars: {Tokens.formItem: FormItemThemeData(errorStyle: errorStyle)}),
                      child: Input(
                        style: style,
                        placeholder: '选填',
                        themeData: AndroidInputThemeData(filled: filled),
                      ),
                    ),
                    Div(child: '备用邮箱'),
                  ],
                ),
              ),
            ),
          ),
        ),
        direction: .rtl,
        brightness: .dark,
      );

  testWidgets('亮色卡面和页面上的默认提示、描边、下划线在静止与悬停时可辨识', (tester) async {
    for (final surface in const [Color(0xffffffff), Color(0xfff6f6fb)]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(bgColor: surface, color: const .new(0xff232137), vars: {Tokens.currentBgColor: surface}),
            child: const Input(placeholder: '输入项目名称'),
          ),
        ),
      );
      final context = tester.element(find.byType(Input));
      for (final filled in [false, true]) {
        final appearance = InputAppearance.of(context, AndroidInputThemeData(filled: filled)).resolve(context);
        final field = appearance.style!;
        for (final state in [field, field.onHover!, field.onFocusWithin!]) {
          final bg = Color.alphaBlend(state.bgColor ?? field.bgColor!, surface);
          expect(contrast(appearance.placeholderStyle!.color!, bg), greaterThanOrEqualTo(4.5));
          expect(contrast(state.border!.borderBottom.borderColor!, bg), greaterThanOrEqualTo(3));
        }
      }
      final disabled = InputAppearance.of(context, null).resolve(context, disabled: true);
      expect(disabled.placeholderStyle!.color!.a, closeTo(.38, .001));
    }
  });

  testWidgets('暗色半透明卡面按实际合成色检查单行和多行提示、必填标记、悬停与焦点描边', (tester) async {
    final surface = Color.alphaBlend(card, base);
    for (final filled in [false, true]) {
      await tester.pumpWidget(page(filled: filled));
      await tester.pumpAndSettle();
      final next = tester.getTopLeft(text('备用邮箱'));
      final context = tester.element(frame);
      expect(Div.of(context).currentBgColor, surface);
      final appearance = InputAppearance.of(context, AndroidInputThemeData(filled: filled)).resolve(context);
      final field = appearance.style!;
      final background = Color.alphaBlend(field.bgColor!, surface);
      expect(contrast(appearance.placeholderStyle!.color!, background), greaterThanOrEqualTo(4.5));
      expect(contrast(field.border!.borderBottom.borderColor!, background), greaterThanOrEqualTo(3));
      expect(contrast(field.onFocus!.border!.borderBottom.borderColor!, background), greaterThanOrEqualTo(3));
      await tester.pumpWidget(page(filled: filled, error: '请填写邮箱'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(text('备用邮箱')), next);
      await tester.pumpWidget(page(filled: filled, error: message));
      await tester.pumpAndSettle();
      final error = tester.widget<Div>(text(message)).style!;
      expect(contrast(error.color!, surface), greaterThanOrEqualTo(4.5));
      expect(tester.widget<Div>(text('*')).style!.color, error.color);
      expect(error.padding!.resolve(.rtl).bottom, greaterThan(0));
      expect(tester.getBottomLeft(text(message)).dy, lessThanOrEqualTo(tester.getTopLeft(text('备用邮箱')).dy));
      final style = tester.widget<Div>(frame).style!;
      for (final state in [style, style.onHover!, style.onFocus!, style.onFocusWithin!]) {
        final bg = Color.alphaBlend(state.bgColor ?? style.bgColor!, surface);
        expect(contrast(state.border!.borderBottom.borderColor!, bg), greaterThanOrEqualTo(3));
      }
    }
  });

  testWidgets('宿主语义色与显式文案、描边颜色均不被默认对比度修正覆盖', (tester) async {
    const custom = Color(0xff493555);
    await tester.pumpWidget(page(token: custom, error: message));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(text(message)).style!.color, custom);
    expect(tester.widget<Div>(frame).style!.border!.borderBottom.borderColor, custom);
    await tester.pumpWidget(
      page(
        error: message,
        errorStyle: const .new(color: custom),
        style: .new(border: .all(borderColor: custom)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(text(message)).style!.color, custom);
    expect(tester.widget<Div>(frame).style!.border!.borderBottom.borderColor, custom);
  });
}
