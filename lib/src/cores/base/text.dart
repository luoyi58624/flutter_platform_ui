import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../components/token.dart' show Tokens;
import '../../official_widgets.dart';
import '../div/index.dart' show Event, Semantics, Style, TextOptions, Div;
import '../div/text/engine.dart' show TextContent;

/// 沿 [Div] 的样式树继承文字样式，支持普通文本和内联组件。
class Text extends StatelessWidget {
  /// 接受 [Div.child] 支持的内容，包括混排列表和顶层 [ValueListenable]。
  ///
  /// 嵌套的 [Text] 作为行内文字，继承外层样式。换行、对齐和最大行数由最外层控制。
  /// 内层直接监听 [ValueListenable] 时保留为独立组件，以便持续更新。
  /// 例如 `Text(['合计：', Text(42, style: TextStyle(fontWeight: .bold)), ' 元'])`。
  const Text(
    Object? text, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    @Deprecated('请使用 textScaler。') this.textScaleFactor,
    this.textScaler,
    this.maxLines,
    this.semanticsIdentifier,
    this.textWidthBasis,
    this.textHeightBehavior,
  }) : data = text,
       textSpan = null;

  /// 支持文字样式和行内组件的富文本。
  const Text.rich(
    InlineSpan span, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    @Deprecated('请使用 textScaler。') this.textScaleFactor,
    this.textScaler,
    this.maxLines,
    this.semanticsIdentifier,
    this.textWidthBasis,
    this.textHeightBehavior,
  }) : textSpan = span,
       data = null;

  final Object? data;
  final InlineSpan? textSpan;

  /// 当前文字的局部样式。默认叠加在继承样式上，设为 `inherit: false` 可独立指定。
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  @Deprecated('请使用 textScaler。')
  final double? textScaleFactor;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsIdentifier;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;

  @override
  Widget build(BuildContext context) {
    final value = textSpan ?? data;
    if (value is ValueListenable<Object?>) {
      // 无需包裹样式时保留 Div 对普通文本的原地更新。
      if (style == null && locale == null) return _buildView(context, value);
      return ValueListenableBuilder<Object?>(
        valueListenable: value,
        builder: (context, current, _) => _buildView(context, _styledChild(current)),
      );
    }
    return _buildView(context, _styledChild(value));
  }

  Object? _styledChild(Object? value) => switch (value) {
    Text() || Iterable() => _span(value),
    null || Widget() || IconData() => value,
    _ when style == null && locale == null && textSpan == null => value,
    _ => _span(value),
  };

  /// 根节点由 Div 提供语义标识，内层文字的标识则保留在对应片段上。
  TextSpan _span(Object? value, {String? identifier}) {
    final items = switch (value) {
      Iterable items => items,
      InlineSpan() || Widget() || IconData() => [value],
      _ => null,
    };
    return TextSpan(
      text: items == null ? value?.toString() : null,
      children: items == null ? null : TextContent.inlineChildren(items.map(_inline)),
      style: style,
      locale: locale,
      semanticsIdentifier: identifier,
    );
  }

  /// 只展开文字，真实组件和需要独立订阅的动态文本仍由 Div 挂载。
  static Object? _inline(Object? item) => switch (item) {
    Text child when child.data is! ValueListenable<Object?> => child._span(
      child.textSpan ?? child.data,
      identifier: child.semanticsIdentifier,
    ),
    Iterable items => items.map(_inline),
    _ => item,
  };

  Widget _buildView(BuildContext context, Object? child) {
    // ignore: deprecated_member_use
    final scaleFactor = textScaleFactor;
    final direction = textDirection ?? Directionality.of(context);
    final color = style?.foreground?.color ?? style?.color;
    return Div(
      // 文字参与命中，点击、拖动继续交给外层事件处理。
      event: const Event(behavior: .translucent),
      style: Style(
        vars: color == null ? null : {Tokens.currentColor: color},
        textOptions: TextOptions(
          locale: locale ?? Localizations.maybeLocaleOf(context),
          textScaler: textScaler ?? (scaleFactor == null ? null : TextScaler.linear(scaleFactor)),
          strutStyle: strutStyle,
          textWidthBasis: textWidthBasis,
          textHeightBehavior: textHeightBehavior ?? DefaultTextHeightBehavior.maybeOf(context),
        ),
        direction: direction,
        textAlign: textAlign,
        textOverflow: overflow ?? style?.overflow,
        softWrap: softWrap,
        maxLines: maxLines,
      ),
      semantics: semanticsIdentifier == null
          ? null
          : Semantics(
              properties: SemanticsProperties(identifier: semanticsIdentifier, textDirection: direction),
            ),
      child: child,
    );
  }
}
