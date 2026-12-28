import 'package:android_system_font_weight/android_system_font_weight.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/div_test_api.dart';

Widget _host(Widget child) => Directionality(
  textDirection: .ltr,
  child: MediaQuery(
    data: MediaQueryData(),
    child: TestFrame(alignment: .topLeft, child: child),
  ),
);

RenderDiv _render(WidgetTester tester, Key key) => tester.renderObject<RenderDiv>(find.byKey(key));

flutter.TextStyle _plainStyle(WidgetTester tester, Key key) =>
    ((_render(tester, key).content as TextEngine?)?.painterForTest.text)!.style!;

double? _wght(flutter.TextStyle style) => style.fontVariations?.where((axis) => axis.axis == 'wght').firstOrNull?.value;

class _RecordingSpan extends TextSpan {
  _RecordingSpan(this.onDown)
    : super(
        text: '自定义事件',
        style: flutter.TextStyle(fontWeight: .w600),
      );

  final VoidCallback onDown;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerDownEvent) onDown();
  }
}

Map<String, flutter.TextStyle> _styles(InlineSpan root) {
  final result = <String, flutter.TextStyle>{};
  root.visitChildren((span) {
    if (span is TextSpan && span.text != null) result[span.text!] = span.style!;
    return true;
  });
  return result;
}

void main() {
  test('M2 更多菜单的 Roboto 和未指定字体的正文按相同字重映射，显式轴优先', () {
    final weights = AndroidSystemFontWeight.getNativeWeights();
    const menu = flutter.TextStyle(fontFamily: 'Roboto', fontWeight: .w500, fontSize: 16, letterSpacing: 0.15);
    expect(TextPainter.defaultFontWeightResolver(menu), weights[500]);
    expect(TextPainter.defaultFontWeightResolver(const flutter.TextStyle(fontWeight: .w500)), weights[500]);
    expect(TextPainter.defaultFontWeightResolver(const flutter.TextStyle()), weights[400]);
    final explicit = menu.copyWith(fontVariations: [FontVariation.weight(520)]);
    expect(TextPainter.defaultFontWeightResolver(explicit), weights[500]);
    final previous = TextPainter.fontWeightResolver;
    addTearDown(() => TextPainter.fontWeightResolver = previous);
    TextPainter.fontWeightResolver = (_) => 670;
    final painter = TextPainter(
      text: TextSpan(text: 'M2 UI', style: explicit),
      textDirection: .ltr,
    );
    addTearDown(painter.dispose);
    expect(_wght(painter.text!.style!), 670);
    final resolved = TextStyleAdapter.resolveSpan(painter.text!, const flutter.TextStyle());
    expect(_wght(_styles(resolved)['M2 UI']!), 520);
  });

  test('默认字重策略无需应用初始化，可直接替换、关闭和恢复', () {
    final previous = TextPainter.fontWeightResolver;
    addTearDown(() => TextPainter.fontWeightResolver = previous);
    expect(previous, TextPainter.defaultFontWeightResolver);
    const span = TextSpan(
      text: '系统字体',
      style: flutter.TextStyle(fontWeight: .w500),
    );
    final painter = TextPainter(text: span, textDirection: .ltr);
    addTearDown(painter.dispose);
    // 桌面测试宿主没有 Android 映射，原始段落不应增加包装层。
    expect(painter.text, same(span));
    TextPainter.fontWeightResolver = (style) => style.fontWeight!.value + 15.0;
    painter.setText(span);
    expect(_wght(painter.text!.style!), 515);
    TextPainter.fontWeightResolver = null;
    painter.setText(span);
    expect(painter.text, same(span));
    TextPainter.fontWeightResolver = TextPainter.defaultFontWeightResolver;
    painter.setText(span);
    expect(painter.text, same(span));
  });

  test('没有回调或回调返回 null 时，排版器直接使用原文', () {
    final previous = TextPainter.fontWeightResolver;
    addTearDown(() => TextPainter.fontWeightResolver = previous);
    final span = TextSpan(
      text: 'hello',
      style: flutter.TextStyle(fontWeight: .w700),
    );
    final painter = TextPainter(textDirection: .ltr);
    addTearDown(painter.dispose);

    TextPainter.fontWeightResolver = null;
    painter.setText(span);
    expect(painter.text, same(span));
    TextPainter.fontWeightResolver = (_) => null;
    painter.setText(span);
    expect(painter.text, same(span));
  });

  test('回调只提供段落默认 wght，原文、fontWeight 和子段显式样式保留', () {
    final previous = TextPainter.fontWeightResolver;
    addTearDown(() => TextPainter.fontWeightResolver = previous);
    var calls = 0;
    final span = TextSpan(
      text: 'hello',
      style: flutter.TextStyle(fontWeight: .w700),
      children: [
        TextSpan(
          text: '子段',
          style: flutter.TextStyle(fontWeight: .w300),
        ),
        TextSpan(
          text: '局部轴',
          style: flutter.TextStyle(fontVariations: [FontVariation.weight(350)]),
        ),
      ],
    );
    TextPainter.fontWeightResolver = (style) {
      calls++;
      expect(style.fontWeight, FontWeight.w700);
      return 500.5;
    };
    final painter = TextPainter(text: span, textDirection: .ltr);
    addTearDown(painter.dispose);
    final defaults = painter.text! as TextSpan;
    expect(calls, 1);
    expect(defaults.style!.fontWeight, FontWeight.w700);
    expect(defaults.style!.fontVariations, [FontVariation.weight(500.5)]);
    expect(defaults.children!.single, same(span));
    final resolved = TextStyleAdapter.resolveSpan(defaults, const flutter.TextStyle()) as TextSpan;
    final original = resolved.children!.single as TextSpan;
    expect(original.style!.fontVariations, [FontVariation.weight(500.5)]);
    expect(original.children![0].style!.fontWeight, FontWeight.w300);
    expect(original.children![0].style!.fontVariations, [FontVariation.weight(500.5)]);
    expect(original.children![1].style!.fontVariations, [FontVariation.weight(350)]);
  });

  testWidgets('连续换字复用默认字重，保留正文显式字体轴', (tester) async {
    final previous = TextPainter.fontWeightResolver;
    addTearDown(() => TextPainter.fontWeightResolver = previous);
    var calls = 0;
    TextPainter.fontWeightResolver = (_) {
      calls++;
      return 670;
    };

    for (final axes in [
      [FontVariation.weight(520), FontVariation('wdth', 90)],
      [FontVariation('wdth', 90)],
      null,
    ]) {
      final key = UniqueKey();
      final style = Style(fontVariationSettings: axes);
      Widget scene(String text) => _host(Div(key: key, style: style, child: text));

      await tester.pumpWidget(scene('初始'));
      final engine = _render(tester, key).content as TextEngine;
      final painter = engine.painterForTest;
      final defaults = painter.text!.style!;
      final initialCalls = calls;
      expect(_wght(defaults), 670);
      for (final value in ['第一次换字', '再次换字']) {
        await tester.pumpWidget(scene(value));
        expect(_render(tester, key).content, same(engine));
        expect(painter.text!.style, same(defaults));
        final resolved = TextStyleAdapter.resolveSpan(painter.text!, const flutter.TextStyle());
        expect(_styles(resolved)[value]!.fontVariations, axes ?? defaults.fontVariations);
        expect(calls, initialCalls);
      }
    }
  });

  testWidgets('显式 wght 原样传递，不随各档 fontWeight 叠加或限制轴值', (tester) async {
    final cases = [1.0, 300.0, 400.0, 590.0, 1000.0];
    final keys = [for (final _ in FontWeight.values) UniqueKey()];
    for (final weight in cases) {
      final axes = [FontVariation('wght', weight), FontVariation('wdth', 90)];
      await tester.pumpWidget(
        _host(
          Div(
            style: Style(fontVariationSettings: axes),
            child: Column(
              mainAxisSize: .min,
              children: [
                for (var i = 0; i < FontWeight.values.length; i++)
                  Div(
                    key: keys[i],
                    style: Style(fontWeight: FontWeight.values[i]),
                    child: '字重 ${FontWeight.values[i].value}',
                  ),
              ],
            ),
          ),
        ),
      );
      for (var i = 0; i < keys.length; i++) {
        final style = _plainStyle(tester, keys[i]);
        expect(style.fontWeight, FontWeight.values[i]);
        expect(style.fontVariations, axes);
        expect(style.fontVariations!.last, FontVariation('wdth', 90));
        expect(_render(tester, keys[i]).committedResolvedStyle.textStyle.fontVariations, same(axes));
      }
    }
  });

  testWidgets('多层继承保留小数轴值，后代 fontWeight 不改变继承轴', (tester) async {
    final normal = UniqueKey();
    final title = UniqueKey();
    final deep = UniqueKey();
    await tester.pumpWidget(
      _host(
        Div(
          style: Style(fontVariationSettings: [FontVariation('wght', 590.5)]),
          child: Column(
            mainAxisSize: .min,
            children: [
              Div(key: normal, child: '正文'),
              Div(
                style: Style(fontWeight: .w500),
                child: Div(
                  style: Style(fontSize: 18),
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      Div(key: title, child: '标题'),
                      Div(
                        key: deep,
                        style: Style(fontWeight: .w600),
                        child: '更粗',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(_wght(_plainStyle(tester, normal)), 590.5);
    expect(_wght(_plainStyle(tester, title)), 590.5);
    expect(_wght(_plainStyle(tester, deep)), 590.5);
    expect(_plainStyle(tester, title).fontWeight, FontWeight.w500);
    expect(_plainStyle(tester, deep).fontWeight, FontWeight.w600);
  });

  testWidgets('继承轴可动态更新与清除，字重变体不修改轴值或重建后代', (tester) async {
    final value = ValueNotifier<double?>(590);
    addTearDown(value.dispose);
    final key = UniqueKey();
    var builds = 0;
    final leaf = Builder(
      builder: (context) {
        builds++;
        return Div(
          key: key,
          style: Style(
            fontWeight: .w500,
            onHover: Style(fontWeight: .w700),
          ),
          child: '动态字重',
        );
      },
    );
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder<double?>(
          valueListenable: value,
          child: leaf,
          builder: (context, weight, child) => Div(
            style: Style(fontVariationSettings: weight == null ? null : [FontVariation('wght', weight)]),
            child: child,
          ),
        ),
      ),
    );
    final initialBuilds = builds;
    expect(_wght(_plainStyle(tester, key)), 590);
    tester.element<DivElement>(find.byKey(key)).setHover(true);
    await tester.pump();
    expect(_plainStyle(tester, key).fontWeight, FontWeight.w700);
    expect(_wght(_plainStyle(tester, key)), 590);
    value.value = 300;
    await tester.pump();
    expect(_wght(_plainStyle(tester, key)), 300);
    tester.element<DivElement>(find.byKey(key)).setHover(false);
    await tester.pump();
    expect(_plainStyle(tester, key).fontWeight, FontWeight.w500);
    expect(_wght(_plainStyle(tester, key)), 300);
    value.value = null;
    await tester.pump();
    expect(_plainStyle(tester, key).fontVariations, isNull);
    expect(_plainStyle(tester, key).fontWeight, FontWeight.w500);
    expect(builds, initialBuilds);
  });

  testWidgets('富文本按 Flutter 规则继承样式，局部轴覆盖与继承隔离均保留原值', (tester) async {
    final key = UniqueKey();
    await tester.pumpWidget(
      _host(
        Div(
          key: key,
          style: Style(fontWeight: .w500, fontVariationSettings: [FontVariation('wght', 590)]),
          child: TextSpan(
            text: '根',
            children: [
              TextSpan(
                text: '细',
                style: flutter.TextStyle(fontWeight: .w200),
                children: [
                  TextSpan(
                    text: '粗',
                    style: flutter.TextStyle(fontWeight: .w700),
                  ),
                ],
              ),
              TextSpan(
                text: '父段',
                style: flutter.TextStyle(fontWeight: .w600),
                children: [
                  TextSpan(
                    text: '子段',
                    style: flutter.TextStyle(fontWeight: .w300),
                  ),
                ],
              ),
              TextSpan(
                text: '局部轴',
                style: flutter.TextStyle(fontVariations: [FontVariation('wght', 300)]),
              ),
              TextSpan(
                text: '清除轴',
                style: flutter.TextStyle(fontVariations: []),
              ),
              TextSpan(
                text: '隔离',
                style: flutter.TextStyle(inherit: false, fontWeight: .w500),
              ),
            ],
          ),
        ),
      ),
    );
    final styles = _styles((_render(tester, key).content as TextEngine?)!.painterForTest.text!);
    for (final text in ['根', '细', '粗', '父段', '子段']) {
      expect(_wght(styles[text]!), 590);
    }
    expect(_wght(styles['局部轴']!), 300);
    expect(styles['清除轴']!.fontVariations, isEmpty);
    expect(styles['隔离']!.fontVariations, isNull);
  });

  testWidgets('交互 TextSpan 保留声明轴值、recognizer 与语义', (tester) async {
    final key = UniqueKey();
    var taps = 0;
    final recognizer = TapGestureRecognizer()..onTap = () => taps++;
    addTearDown(recognizer.dispose);
    await tester.pumpWidget(
      _host(
        Div(
          key: key,
          style: Style(fontVariationSettings: [FontVariation('wght', 590)]),
          child: TextSpan(
            text: '点击',
            style: flutter.TextStyle(fontWeight: .w500),
            recognizer: recognizer,
            semanticsLabel: '点击标题',
            semanticsIdentifier: 'title',
          ),
        ),
      ),
    );
    final span = (_render(tester, key).content as TextEngine?)!.painterForTest.text! as TextSpan;
    expect(_wght(span.style!), 590);
    expect(span.recognizer, same(recognizer));
    expect(span.semanticsLabel, '点击标题');
    expect(span.semanticsIdentifier, 'title');
    await tester.tap(find.byKey(key));
    expect(taps, 1);
  });

  testWidgets('替换字重样式后继续派发自定义 TextSpan 的事件', (tester) async {
    final key = UniqueKey();
    var downs = 0;
    await tester.pumpWidget(
      _host(
        Div(
          key: key,
          style: Style(fontVariationSettings: [FontVariation('wght', 590)]),
          child: _RecordingSpan(() => downs++),
        ),
      ),
    );
    final span = (_render(tester, key).content as TextEngine?)!.painterForTest.text! as TextSpan;
    expect(_wght(span.style!), 590);
    await tester.tap(find.byKey(key));
    expect(downs, 1);
  });

  testWidgets('独立图标保留原始轴，没有 wght 的正文不新增字重轴', (tester) async {
    final icon = UniqueKey();
    final text = UniqueKey();
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: .min,
          children: [
            Div(
              key: icon,
              style: Style(fontWeight: .w500, fontVariationSettings: [FontVariation('wght', 590)]),
              child: IconData(0xe000, fontFamily: 'test-icons'),
            ),
            Div(
              key: text,
              style: Style(fontWeight: .w500, fontVariationSettings: [FontVariation('wdth', 90)]),
              child: '普通文字',
            ),
          ],
        ),
      ),
    );
    expect(_wght(_plainStyle(tester, icon)), 590);
    expect(_plainStyle(tester, text).fontVariations, [FontVariation('wdth', 90)]);
  });
}
