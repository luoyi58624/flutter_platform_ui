import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

import '../../app/index.dart' show Components, Tokens;

part 'style.dart';

/// 卡片是独立的读屏区域，正文和内部控件仍可单独访问。
class const Card({
  super.key,

  /// 卡面样式，省略时读取 [Tokens.card]。
  final Style? style,

  /// 整卡交互。普通区域仅监听事件，不自动增加按钮语义。
  final Event? event,

  /// 禁用整卡及内部控件。动态切换时始终传布尔值，保持子树的焦点边界。
  final bool? disabled,

  /// 省略表示普通区域，false 表示可选择但尚未选中。
  final bool? selected,

  /// 是否自动获取焦点。
  final bool autofocus = false,

  /// 由调用方持有和释放。
  final FocusNode? focusNode,

  /// 区域名称，不覆盖正文。
  final String? semanticLabel,

  /// 文字、图标、监听值或自定义组件。
  final Object? child,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  CardState createState() => Components.instance.createCardState();
}

/// 统一卡面焦点和语义边界，平台可以替换卡面和正文。
class CardState extends State<Card> {
  @override
  Widget build(BuildContext context) => buildCard(
    style: widget.style ?? StyleContext(context).getStyle(Tokens.card) ?? _defaultStyle,
    event: widget.event,
    child: widget.child,
  );

  /// 标题与正文不同时隔离语义；禁用切换不替换原控件，也不丢弃监听值。
  @protected
  Div buildCard({required Style style, required Event? event, required Object? child}) {
    final label = widget.semanticLabel;
    final disabled = widget.disabled;
    if (child != null &&
        child is! Widget &&
        (label != null && label != child ||
            disabled != null && (child is Iterable || child is InlineSpan || child is ValueListenable))) {
      child = Div(
        style: .new(textOptions: style.textOptions),
        child: child,
      );
    }
    return .new(
      style: style,
      event: event,
      disabled: disabled ?? false,
      selected: widget.selected ?? false,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      semantics: .new(
        container: true,
        explicitChildNodes: true,
        label: label,
        selected: widget.selected,
        enabled: disabled == null ? null : !disabled,
        blockUserActions: disabled ?? false,
      ),
      child: disabled != null && child is Widget ? ExcludeFocus(excluding: disabled, child: child) : child,
    );
  }
}
