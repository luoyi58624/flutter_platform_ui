import '../../flutter_widgets.dart' show ExcludeFocus, InlineSpan, RenderObjectElement, Widget;
import '../cores/div/element/element.dart' show DivElement;
import '../cores/div/index.dart' show Div, Semantics, Style;

/// 无预设外观的卡片，正文和内部控件保留各自的语义节点。
class Card extends Div {
  /// 通过 [style] 指定背景、边框和内边距，默认不添加装饰。
  /// [event] 只处理交互，[autofocus] 和 [focusNode] 只控制焦点，不添加按钮语义。
  /// [focusNode] 由调用方持有并释放。[disabled] 禁用交互时仍保留可读内容。
  /// 动态切换禁用状态时始终传入布尔值，以保持子树的焦点边界稳定。
  /// 省略 [selected] 表示普通区域，显式传入 false 表示可选择但尚未选中。
  const Card({
    super.key,
    super.style,
    super.event,
    bool? disabled,
    bool? selected,
    super.autofocus,
    super.focusNode,
    this.semanticLabel,
    super.child,
  }) : _semanticEnabled = disabled == null ? null : !disabled,
       _semanticSelected = selected,
       super(disabled: disabled ?? false, selected: selected ?? false);

  /// 供读屏识别的区域名称，正文和内部控件仍可独立访问。
  final String? semanticLabel;

  // Div 用布尔值驱动样式；语义还需区分普通区域和显式声明的可用、选中状态。
  final bool? _semanticEnabled;
  final bool? _semanticSelected;
  static const _region = Semantics(container: true, explicitChildNodes: true);
  static final _regions = Expando<Semantics>('Card semantics');

  /// 普通卡片共享常量边界，有名称或状态的卡片按实例复用语义声明。
  @override
  Semantics get semantics {
    if (semanticLabel == null && _semanticSelected == null && _semanticEnabled == null) return _region;
    return _regions[this] ??= Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      selected: _semanticSelected,
      enabled: _semanticEnabled,
      blockUserActions: disabled,
    );
  }

  @override
  RenderObjectElement createElement() => _CardElement(this);
}

class _CardElement extends DivElement {
  _CardElement(Card super.widget);

  /// 显式区域名称不能覆盖正文。只有声明了禁用状态的卡片才为子控件建立焦点边界。
  @override
  Object? resolveContent(Object? child) {
    if (child == null) return null;
    final card = widget as Card;
    final separateLabel = card.semanticLabel != null && card.semanticLabel != card.child;
    if (!separateLabel && card._semanticEnabled == null) return child;
    if (child is! Widget && (separateLabel || child is Iterable || child is InlineSpan)) {
      child = Div(
        style: Style(textOptions: card.style?.textOptions),
        child: child,
      );
    }
    if (card._semanticEnabled == null || child is! Widget) return child;
    return ExcludeFocus(excluding: card.disabled, child: child);
  }
}
