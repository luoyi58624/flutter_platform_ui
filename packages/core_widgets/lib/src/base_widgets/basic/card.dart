import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 带圆角和细边框的卡片，正文和内部控件保留各自的语义节点。
class Card extends Div {
  /// [style] 整份替换预设外观，传入空样式即可去掉装饰和内边距。
  /// [event] 只处理交互，[autofocus] 和 [focusNode] 只控制焦点，不添加按钮语义。
  /// [focusNode] 由调用方持有并释放。[disabled] 禁用交互时仍保留可读内容。
  /// 动态切换禁用状态时始终传入布尔值，以保持子树的焦点边界稳定。
  /// 省略 [selected] 表示普通区域，显式传入 false 表示可选择但尚未选中。
  const Card({
    super.key,
    super.style,
    this.inheritTheme = true,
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

  /// 未指定样式时读取 [Tokens.card] 或使用默认外观。只复用语义边界时可关闭。
  final bool inheritTheme;

  static const _defaultStyle = Style(
    padding: .all(12),
    bgColor: .new(0xffffffff),
    color: .new(0xff344563),
    border: .all(borderColor: .new(0xffc2cddd)),
    borderRadius: .all(.circular(8)),
    onSelected: .new(
      bgColor: .new(0xfff4f7fc),
      border: .all(borderColor: .new(0xff2861dd)),
    ),
    onDisabled: .new(opacity: .45),
  );

  @override
  DivElement createElement() => _CardElement(this);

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

  /// 显式区域名称不能覆盖正文。只有声明了禁用状态的卡片才为子控件建立焦点边界。
  @override
  Object? resolveContent(Object? child) {
    if (child == null) return null;
    final separateLabel = semanticLabel != null && semanticLabel != this.child;
    if (!separateLabel && _semanticEnabled == null) return child;
    if (child is! Widget && (separateLabel || child is Iterable || child is InlineSpan)) {
      child = Div(
        style: Style(textOptions: style?.textOptions),
        child: child,
      );
    }
    if (_semanticEnabled == null || child is! Widget) return child;
    return ExcludeFocus(excluding: disabled, child: child);
  }
}

class _CardElement(super.widget) extends DivElement {
  @override
  Style? get widgetStyle {
    final card = widget as Card;
    if (card.style != null || !card.inheritTheme) return card.style;
    return StyleContext(this).getStyle(Tokens.card) ?? Card._defaultStyle;
  }
}
