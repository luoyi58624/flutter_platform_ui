import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/div_test_api.dart';

ResolvedStyle _resolve(Style? style, {ResolvedStyle? parent, int state = 0}) =>
    StyleEngin.evaluate(style: style, parent: parent, state: state);

void main() {
  test('高级配置逐字段合并，copyWith 区分未传入与显式清空', () {
    final base = TextOptions(
      locale: Locale('ja'),
      textWidthBasis: TextWidthBasis.longestLine,
      leadingDistribution: TextLeadingDistribution.proportional,
    );
    final merged = Style(textOptions: base).merge(
      Style(
        textOptions: TextOptions(textWidthBasis: TextWidthBasis.parent, textBaseline: TextBaseline.ideographic),
      ),
    );
    expect(merged.textOptions!.locale, Locale('ja'));
    expect(merged.textOptions!.textWidthBasis, TextWidthBasis.parent);
    expect(merged.textOptions!.textBaseline, TextBaseline.ideographic);
    expect(base.copyWith().locale, Locale('ja'));
    expect(base.copyWith(locale: null).locale, isNull);
    expect(base.copyWith(leadingDistribution: null).leadingDistribution, isNull);
    expect(merged.copyWith(textOptions: null).textOptions, isNull);
  });

  test('全部高级文字选项进入当前快照，不进入子级的继承投影', () {
    final options = TextOptions(
      locale: Locale('ja'),
      textScaler: TextScaler.linear(2),
      strutStyle: StrutStyle(fontSize: 20),
      textWidthBasis: TextWidthBasis.longestLine,
      textHeightBehavior: TextHeightBehavior(applyHeightToFirstAscent: false),
      leadingDistribution: TextLeadingDistribution.proportional,
      textBaseline: TextBaseline.ideographic,
    );
    final style = Style(textOptions: options);
    final parent = _resolve(style);
    expect(style.textOptions, same(options));
    expect(parent.textOptions, same(options));
    expect(parent, isNot(_resolve(null)));
    expect(parent.inheritedValuesDiffer(_resolve(null)), isFalse);
    expect(parent.effectiveTextStyle().textBaseline, TextBaseline.ideographic);
    expect(_resolve(null, parent: parent), _resolve(null));
  });

  test('字体回退、特性、可变轴和字距保持继承与变体', () {
    final base = Style(
      fontFamilyFallback: ['Ahem'],
      fontFeatureSettings: [FontFeature.tabularFigures()],
      fontVariationSettings: [FontVariation('wght', 590)],
      letterSpacing: 2,
      onHover: Style(
        fontFamilyFallback: ['Roboto'],
        fontFeatureSettings: [FontFeature.disable('liga')],
        fontVariationSettings: [FontVariation('wght', 350)],
        letterSpacing: 4,
      ),
    );
    for (final active in [false, true]) {
      final parent = _resolve(base, state: active ? 1 << DivState.hovered.index : 0);
      final child = _resolve(null, parent: parent).textStyle;
      final expected = active ? base.onHover! : base;
      expect(child.fontFamilyFallback, expected.fontFamilyFallback);
      expect(child.fontFeatures, expected.fontFeatureSettings);
      expect(child.fontVariations, expected.fontVariationSettings);
      expect(child.letterSpacing, expected.letterSpacing);
    }
  });

  testWidgets('系统词间距只影响文本排版，撤销后恢复默认值', (tester) async {
    const child = Div(style: .new(letterSpacing: 1), child: 'one two');
    for (final spacing in <double?>[null, 4, null]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: MediaQuery(
            data: .new(wordSpacingOverride: spacing),
            child: child,
          ),
        ),
      );
      final render = tester.renderObject<RenderDiv>(find.byWidget(child));
      final style = (render.content as TextEngine).painterForTest.text!.style!;
      expect(style.wordSpacing, spacing);
      expect(style.letterSpacing, 1);
      expect(render.committedResolvedStyle.textStyle.wordSpacing, isNull);
    }
  });

  final variants = <String, Style Function(Style)>{
    'onHover': (value) => Style(onHover: value),
    'onTap': (value) => Style(onTap: value),
    'onFocus': (value) => Style(onFocus: value),
    'onFocusVisible': (value) => Style(onFocusVisible: value),
    'onFocusWithin': (value) => Style(onFocusWithin: value),
    'onSelected': (value) => Style(onSelected: value),
    'onDisabled': (value) => Style(onDisabled: value),
    'onSelection': (value) => Style(onSelection: value),
    'onDark': (value) => Style(onDark: value),
    'xs': (value) => Style(xs: value),
    'sm': (value) => Style(sm: value),
    'md': (value) => Style(md: value),
    'lg': (value) => Style(lg: value),
    'xl': (value) => Style(xl: value),
    'starting': (value) => Style(starting: value),
    'keyframe': (value) => Style(
      animation: [
        Animation(keyframes: {0: value, 100: Style(opacity: 1)}, animationDuration: Duration(milliseconds: 100)),
      ],
    ),
  };
  for (final variant in variants.entries) {
    test('高级配置禁止进入 ${variant.key}，未命中的声明也拒绝', () {
      final local = Style(textOptions: TextOptions(leadingDistribution: TextLeadingDistribution.even));
      _resolve(local); // 在基础层校验通过，复用到变体时仍应拒绝。
      final invalid = variant.value(local);
      expect(() => _resolve(invalid), throwsArgumentError);
      expect(() => _resolve(Style(onHover: invalid)), throwsArgumentError);
    });
  }

  testWidgets('祖先高级选项不会穿过纯盒影响文本，常用字段变体保持有效', (tester) async {
    final parentKey = GlobalKey();
    final leafKey = GlobalKey();
    final bridgeKey = GlobalKey();
    final leaf = Div(
      key: leafKey,
      style: Style(
        fontWeight: FontWeight.w400,
        onHover: Style(fontWeight: FontWeight.w700),
      ),
      child: 'one two',
    );
    Widget tree(TextLeadingDistribution? distribution) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(
          key: parentKey,
          style: Style(textOptions: distribution == null ? null : TextOptions(leadingDistribution: distribution)),
          child: Div(key: bridgeKey, child: leaf),
        ),
      ),
    );
    await tester.pumpWidget(tree(TextLeadingDistribution.proportional));
    final render = tester.renderObject<RenderDiv>(find.byKey(leafKey));
    final engine = render.content as TextEngine;
    expect(engine.painterForTest.text!.style!.leadingDistribution, TextLeadingDistribution.even);
    DivElement.from(render)!.setHover(true);
    await tester.pump();
    expect(engine.painterForTest.text!.style!.fontWeight, FontWeight.w700);
    for (final distribution in <TextLeadingDistribution?>[TextLeadingDistribution.even, null]) {
      await tester.pumpWidget(tree(distribution));
      expect(render.content, same(engine));
      expect(engine.painterForTest.text!.style!.leadingDistribution, TextLeadingDistribution.even);
      expect(engine.painterForTest.text!.style!.fontWeight, FontWeight.w700);
      expect(tester.renderObject<RenderDiv>(find.byKey(parentKey)).content, isNull);
      expect(tester.renderObject<RenderDiv>(find.byKey(bridgeKey)).content, isNull);
    }
  });

  testWidgets('移除局部选项恢复当前环境与默认值，不读取祖先高级选项', (tester) async {
    final key = GlobalKey();
    Widget tree(TextOptions? local) => Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: TestFrame(
          alignment: Alignment.topLeft,
          child: Div(
            style: Style(
              fontWeight: FontWeight.w500,
              textOptions: TextOptions(
                leadingDistribution: TextLeadingDistribution.proportional,
                textScaler: TextScaler.linear(3),
                textBaseline: TextBaseline.ideographic,
              ),
            ),
            child: Div(
              key: key,
              style: Style(textOptions: local),
              child: 'local options',
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      tree(TextOptions(leadingDistribution: TextLeadingDistribution.proportional, textScaler: TextScaler.noScaling)),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = render.content as TextEngine;
    expect(engine.painterForTest.text!.style!.leadingDistribution, TextLeadingDistribution.proportional);
    expect(engine.painterForTest.textScaler.scale(10), 10);
    await tester.pumpWidget(tree(null));
    expect(render.content, same(engine));
    expect(engine.painterForTest.text!.style!.leadingDistribution, TextLeadingDistribution.even);
    expect(engine.painterForTest.text!.style!.textBaseline, isNull);
    expect(engine.painterForTest.text!.style!.fontWeight, FontWeight.w500);
    expect(engine.painterForTest.textScaler.scale(10), 15);
  });

  testWidgets('仅父级对齐变化时，复用的子节点也会重新排版', (tester) async {
    final key = GlobalKey();
    final child = Div(key: key, child: 'inherited alignment');
    Widget tree(TextAlign? align) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(
          style: Style(textAlign: align),
          child: child,
        ),
      ),
    );

    await tester.pumpWidget(tree(TextAlign.right));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = render.content as TextEngine;
    final text = render.committedResolvedStyle.textStyle;
    expect(engine.painterForTest.textAlign, TextAlign.right);
    await tester.pumpWidget(tree(TextAlign.center));
    expect(engine.painterForTest.textAlign, TextAlign.center);
    await tester.pumpWidget(tree(null));
    expect(engine.painterForTest.textAlign, TextAlign.start);
    expect(render.committedResolvedStyle.textStyle, same(text));
  });

  testWidgets('只修改段落或本地装饰也会更新同一个文字引擎，清除后恢复默认', (tester) async {
    final key = GlobalKey();
    Widget tree(Style style) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(key: key, style: style, child: 'local paint'),
      ),
    );

    await tester.pumpWidget(tree(const Style()));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = render.content as TextEngine;
    final inherited = render.committedResolvedStyle.textStyle;
    await tester.pumpWidget(tree(const Style(textAlign: TextAlign.end)));
    expect(engine.painterForTest.textAlign, TextAlign.end);
    await tester.pumpWidget(tree(const Style(maxLines: 1, textOverflow: TextOverflow.ellipsis)));
    expect(engine.painterForTest.textAlign, TextAlign.start);
    expect(engine.painterForTest.maxLines, 1);
    expect(engine.painterForTest.ellipsis, '…');
    await tester.pumpWidget(tree(const Style()));
    expect(engine.painterForTest.maxLines, isNull);
    expect(engine.painterForTest.ellipsis, isNull);

    const background = Color(0xff123456);
    await tester.pumpWidget(tree(const Style(textBackgroundColor: background)));
    expect(engine.painterForTest.text!.style!.backgroundColor, background);
    await tester.pumpWidget(tree(const Style(textDecorationLine: TextDecoration.underline)));
    expect(engine.painterForTest.text!.style!.backgroundColor, isNull);
    expect(engine.painterForTest.text!.style!.decoration, TextDecoration.underline);
    await tester.pumpWidget(tree(const Style()));
    expect(engine.painterForTest.text!.style!.decoration, isNull);
    expect(render.content, same(engine));
    expect(render.committedResolvedStyle.textStyle, same(inherited));
  });
}
