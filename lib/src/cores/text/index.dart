import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../official_widgets.dart';

import '../../commons/token.dart' show ElTokens;
import '../div/index.dart' show ElEvent, ElSemantics, ElStyle, ElTextOptions, ElView;
import '../div/text/engine.dart' show TextContent;

/// 沿 [ElView] 的样式树继承文字样式，支持普通文本和内联组件。
class ElText extends StatelessWidget {
  /// 接受 [ElView.child] 支持的内容，包括混排列表和顶层 [ValueListenable]。
  const ElText(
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
  const ElText.rich(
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

  /// 根文本的局部样式。默认叠加在继承样式上，设为 `inherit: false` 可独立指定。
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
    // 无需包裹样式时保留 ElView 对普通文本的原地更新。
    if (style == null && locale == null && textSpan == null) return _buildView(context, value);
    if (value is ValueListenable<Object?>) {
      return ValueListenableBuilder<Object?>(
        valueListenable: value,
        builder: (context, current, _) => _buildView(context, _styledChild(current)),
      );
    }
    return _buildView(context, _styledChild(value));
  }

  Object? _styledChild(Object? value) => switch (value) {
    null || Widget() || IconData() => value,
    InlineSpan span => TextSpan(children: [span], style: style, locale: locale),
    Iterable items => TextSpan(children: TextContent.inlineChildren(items), style: style, locale: locale),
    _ => TextSpan(text: value.toString(), style: style, locale: locale),
  };

  Widget _buildView(BuildContext context, Object? child) {
    // ignore: deprecated_member_use
    final scaleFactor = textScaleFactor;
    final direction = textDirection ?? Directionality.of(context);
    final color = style?.foreground?.color ?? style?.color;
    return ElView(
      // 文字参与命中，点击、拖动继续交给外层事件处理。
      event: const ElEvent(behavior: .translucent),
      style: ElStyle(
        vars: color == null ? null : {ElTokens.currentColor: color},
        textOptions: ElTextOptions(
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
          : ElSemantics(
              properties: SemanticsProperties(identifier: semanticsIdentifier, textDirection: direction),
            ),
      child: child,
    );
  }
}
