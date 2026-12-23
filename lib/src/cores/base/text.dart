import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../official_widgets.dart';
import '../div/element/element.dart' show DivElement;
import '../div/index.dart' show Div, Event, Semantics, Style, TextOptions;
import '../div/style/cascade/spec.dart' show StyleSpec;
import '../div/text/engine.dart' show TextContent;

/// 使用 [Div] 直接排版的文字。段落设置写在 [Style]，高级排版参数写在 [TextOptions]。
class Text extends Div {
  /// 支持 [Div.child] 的所有内容。嵌套文字只合并行内样式，整段由外层统一换行。
  ///
  /// 例如 `Text(['合计：', Text(42, style: Style(fontWeight: .bold)), ' 元'])`。
  const Text(
    Object? data, {
    super.key,
    super.style,
    super.event = _defaultEvent,
    super.semantics,
    super.focusNode,
    super.autofocus,
    super.disabled,
    super.selected,
    this.semanticsIdentifier,
  }) : textSpan = null,
       super(child: data);

  /// 显式声明富文本。即使只包含单个文字片段，也不交给全局文本解析器换字。
  const Text.rich(
    InlineSpan span, {
    super.key,
    super.style,
    super.event = _defaultEvent,
    super.semantics,
    super.focusNode,
    super.autofocus,
    super.disabled,
    super.selected,
    this.semanticsIdentifier,
  }) : textSpan = span,
       super(child: span);

  // 文字参与命中，点击和拖动默认交给外层。
  static const _defaultEvent = Event(behavior: .translucent);

  /// 普通构造接收的原始内容。
  Object? get data => textSpan == null ? child : null;

  /// 由 [Text.rich] 显式传入的片段。
  final InlineSpan? textSpan;

  /// 文字或行内片段的语义标识。显式传入的 [semantics] 优先。
  final String? semanticsIdentifier;

  @override
  Semantics? get semantics =>
      super.semantics ??
      (semanticsIdentifier == null
          ? null
          : Semantics(properties: SemanticsProperties(identifier: semanticsIdentifier)));

  /// 有独立交互、语义或订阅的文字需要真实节点，不能压成静态片段。
  bool get _canInline =>
      identical(event, _defaultEvent) &&
      super.semantics == null &&
      focusNode == null &&
      !autofocus &&
      !disabled &&
      !selected &&
      key is! GlobalKey &&
      child is! ValueListenable<Object?> &&
      StyleSpec.variantStatesMaskOf(style) == 0;

  @override
  RenderObjectElement createElement() => _TextElement(this);
}

/// 复用 Div 的挂载、监听和原地更新，只在内容结构变化时展开嵌套文字。
class _TextElement extends DivElement {
  _TextElement(Text super.widget);

  @override
  Object? resolveContent(Object? child) {
    if ((widget as Text).textSpan != null || child is Text || child is Iterable) return _span(child);
    return child;
  }

  /// 根节点的样式由 Div 级联，只有内层需要把局部文字声明转为片段样式。
  static TextSpan _span(Object? value, [Text? nested]) {
    final items = switch (value) {
      Iterable items => items,
      InlineSpan() || Widget() || IconData() => [value],
      _ => null,
    };
    final style = nested?.style;
    return TextSpan(
      text: items == null ? value?.toString() : null,
      children: items == null ? null : TextContent.inlineChildren(items.map(_inline)),
      style: style == null ? null : Style.toTextStyle(style),
      locale: style?.textOptions?.locale,
      semanticsIdentifier: nested?.semanticsIdentifier,
    );
  }

  static Object? _inline(Object? item) => switch (item) {
    Text text when text._canInline => _span(text.child, text),
    Iterable items => items.map(_inline),
    _ => item,
  };
}
