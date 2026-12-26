import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart' show WidgetSpan;
import '../../../styles/style/resolved.dart' show InheritedBox;
import 'icon_span.dart' show FontIconSpan;

/// 合并行内样式并构造选中文字的覆盖层。
abstract final class TextStyleAdapter {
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
