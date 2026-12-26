import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart' show WidgetSpan;
import '../../../styles/style/resolved.dart';
import '../../../styles/style/style.dart';
import 'icon_span.dart' show FontIconSpan;

/// Style 与 Flutter 文本样式之间的转换。
abstract final class TextStyleAdapter {
  /// 将组件实际声明转换为稀疏文本样式。
  static TextStyle fromStyle(Style? s) => TextStyle(
    color: s?.color,
    fontSize: s?.fontSize,
    fontWeight: s?.fontWeight,
    fontStyle: s?.fontStyle,
    fontFamily: s?.fontFamily,
    fontFamilyFallback: s?.fontFamilyFallback,
    height: s?.lineHeight,
    leadingDistribution: s?.textOptions?.leadingDistribution,
    letterSpacing: s?.letterSpacing,
    wordSpacing: s?.wordSpacing,
    fontFeatures: s?.fontFeatureSettings,
    fontVariations: s?.fontVariationSettings,
    textBaseline: s?.textOptions?.textBaseline,
    decoration: s?.textDecorationLine,
    decorationColor: s?.textDecorationColor,
    decorationStyle: s?.textDecorationStyle,
    decorationThickness: s?.textDecorationThickness,
    backgroundColor: s?.textBackgroundColor,
    shadows: s?.textShadow,
  );

  /// 合并常用继承样式与当前文本的局部配置。
  static TextStyle fromInheritedText(InheritedText s, {TextOptions? options}) => TextStyle(
    color: s.color,
    fontSize: s.fontSize,
    fontWeight: s.fontWeight,
    fontStyle: s.fontStyle,
    fontFamily: s.fontFamily,
    fontFamilyFallback: s.fontFamilyFallback,
    height: s.lineHeight,
    leadingDistribution: options?.leadingDistribution ?? TextLeadingDistribution.even,
    letterSpacing: s.letterSpacing,
    wordSpacing: s.wordSpacing,
    fontFeatures: s.fontFeatureSettings,
    fontVariations: s.fontVariationSettings,
    textBaseline: options?.textBaseline,
    decoration: s.textDecorationLine,
    decorationColor: s.textDecorationColor,
    decorationStyle: s.textDecorationStyle,
    decorationThickness: s.textDecorationThickness,
    backgroundColor: s.textBackgroundColor,
    shadows: s.textShadow,
  );

  /// span 按 Flutter 规则合并样式，粗体覆盖根字重，间距覆盖普通文本节点。
  static InlineSpan resolveSpan(
    InlineSpan span,
    TextStyle parent, {
    bool bold = false,
    TextStyle? spacing,
    InheritedBox? icons,
    Color? selected,
    bool overlay = false,
  }) {
    // 图标不继承正文的粗体、行高和字距；选区覆盖层复用已解析的图标。
    if (span is FontIconSpan) return icons == null ? span : span.resolve(icons);
    var style = parent.merge(span.style);
    if (bold) style = style.copyWith(fontWeight: FontWeight.bold);
    final textSpacing = spacing != null && span.runtimeType == TextSpan ? spacing : null;
    if (textSpacing != null) style = style.merge(textSpacing);
    final output = overlay ? selectedForColor(style, selected) : style;
    if (span is WidgetSpan) {
      return WidgetSpan(child: span.child, alignment: span.alignment, baseline: span.baseline, style: output);
    }
    if (span is! TextSpan) return span;
    return TextSpan(
      text: span.text,
      style: output,
      children: span.children
          ?.map(
            (child) =>
                resolveSpan(child, style, spacing: textSpacing, icons: icons, selected: selected, overlay: overlay),
          )
          .toList(),
      recognizer: span.recognizer,
      mouseCursor: span.mouseCursor,
      onEnter: span.onEnter,
      onExit: span.onExit,
      semanticsLabel: span.semanticsLabel,
      semanticsIdentifier: span.semanticsIdentifier,
      locale: span.locale,
      spellOut: span.spellOut,
    );
  }

  /// 选中覆盖层只清除背景、替换字色，保留完整排版样式。
  static TextStyle selectedForColor(TextStyle style, Color? color) => style.copyWith(
    foreground: color == null ? style.foreground : (Paint()..color = color),
    background: Paint()..color = const Color(0x00000000),
  );

  /// 编辑器与只读文本共用选中覆盖层的样式变换。
  static InlineSpan selectionOverlaySpan(InlineSpan span, {Color? textColor}) =>
      resolveSpan(span, const TextStyle(), selected: textColor, overlay: true);
}
