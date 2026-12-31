import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import 'package:core_widgets/flutter_widgets.dart';

import '../../../cores/div/div.dart' show DivContentAccess;
import '../../../cores/div/element/element.dart' show DivElement, DivInheritance;
import '../../../cores/div/index.dart' show Div, Semantics, StyleContext;
import '../../../cores/div/style/engin/bit_mask.dart' show FieldMask;
import '../../../cores/div/style/engin/engin.dart' show StyleSpec;
import '../../../cores/div/style/engin/field_spec.dart' show textGroupMask;
import '../../../cores/div/text/inline.dart' show InlineSpanProvider;
import '../../../events/event.dart' show Event;
import '../../../styles/style/style.dart' show Style, StyleVariants, TextOptions;

/// 使用 [Div] 直接排版的文字。段落设置写在 [Style]，高级排版参数写在 [TextOptions]。
/// 焦点、禁用和选中状态由外层控件管理。
class Text extends Div {
  /// 支持 [Div.child] 的所有内容。纯文字的嵌套样式先合并预设，再由外层统一换行和选择。
  /// 需要独立盒子、交互或监听的内容仍作为 [WidgetSpan] 挂载。
  ///
  /// 例如 `Text(['合计：', Text(42, style: Style(fontWeight: .bold)), ' 元'])`。
  const Text(
    Object? data, {
    super.key,
    super.style,
    super.event = _defaultEvent,
    super.semantics,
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

  /// 子类指定要合并的样式变量，普通文字不读取预设。
  @protected
  Symbol? get styleToken => null;

  @override
  Semantics? get semantics =>
      super.semantics ??
      (semanticsIdentifier == null
          ? null
          : Semantics(properties: SemanticsProperties(identifier: semanticsIdentifier)));

  /// 语义标识可以随片段传递，独立交互、语义节点和监听则需要保留 Element。
  bool get _canInline =>
      identical(event, _defaultEvent) &&
      super.semantics == null &&
      key is! GlobalKey &&
      child is! ValueListenable<Object?>;

  @override
  DivElement createElement() => _TextElement(this);
}

/// 复用 Div 的挂载、监听和原地更新，在内容或行内预设变化时展开嵌套文字。
class _TextElement extends DivElement {
  _TextElement(Text super.widget);

  bool _usesInlineTokens = false;

  @override
  Style? get widgetStyle {
    final text = widget as Text;
    final token = text.styleToken;
    return token == null ? text.style : StyleContext(this).getStyle(token, text.style);
  }

  @override
  void performRebuild() {
    // 变量通知只标记节点重建；即使外层是同一个 const Text，也要刷新段落中的预设。
    if (_usesInlineTokens) markContentNeedsBuild();
    super.performRebuild();
  }

  @override
  Object? resolveContent(Object? child) {
    _usesInlineTokens = false;
    if ((widget as Text).textSpan != null || child is Text || child is InlineSpanProvider || child is Iterable) {
      return _span(child);
    }
    return child;
  }

  /// 根节点的样式由 Div 级联，只有内层需要把局部文字声明转为片段样式。
  TextSpan _span(Object? value, {Style? style, String? semanticsIdentifier}) {
    final items = switch (value) {
      Iterable items => items,
      InlineSpan() || Widget() || IconData() => [value],
      _ => null,
    };
    return TextSpan(
      text: items == null ? value?.toString() : null,
      children: items == null ? null : DivContentAccess.inlineChildren(items.map(_inline)),
      style: style == null ? null : Style.toTextStyle(style),
      locale: style?.textOptions?.locale,
      semanticsIdentifier: semanticsIdentifier,
    );
  }

  /// 在段落自身的变量表上订阅，包含外层 Text 局部覆盖的预设。仅有预设不应拆出独立选区。
  Object? _inline(Object? item) {
    if (item is Iterable) return item.map(_inline);
    if (item is! Text || !item._canInline) return item;
    var style = item.style;
    if (item.styleToken case final token?) {
      _usesInlineTokens = true;
      final preset = readVariableForBuild(this, token) as Style?;
      style = preset?.merge(style) ?? style;
    }
    if (style != null && !_isInlineStyle(style)) return item;
    return _span(item.child, style: style, semanticsIdentifier: item.semanticsIdentifier);
  }

  /// 变体、独立选区和盒模型不能转成文字样式，例如按键的边框和上下标的位移。
  static bool _isInlineStyle(Style style) =>
      StyleVariants.isPlain(style) &&
      style.vars == null &&
      style.options == null &&
      style.userSelect == null &&
      FieldMask.andNot(StyleSpec.of(style).declaredMask, textGroupMask).isEmpty;
}
