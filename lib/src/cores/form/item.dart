import '../../official_widgets.dart';
import '../div/index.dart' show Style, Transform, Div;
import '../stack/index.dart' show ElPositioned, ElStackView;

import 'form.dart';
import 'rule.dart' show RequiredFormRule;

/// 将控件绑定到表单字段；不在 [Form] 内时仍可显示标签和外部错误。
class const FormItem({
  super.key,

  /// 对应 [Form.model] 的字段名。省略时子控件不接管表单值。
  final String? prop,
  final String? label,
  final double? labelWidth,
  final FormLabelPosition? labelPosition,

  /// 只控制必填标记，省略时从字段规则推导。
  final bool? required,

  /// 非 null 时优先于表单校验结果，空串隐藏错误。
  final String? error,

  /// 实例样式覆盖 [Form.$itemStyle] 中的同名属性。
  final Style? style,

  /// 标签样式，覆盖 [Form.$itemLabelStyle]。
  final Style? labelStyle,

  /// 提示样式，覆盖 [Form.$itemErrorStyle]。必填标记只复用其颜色。
  final Style? errorStyle,
  required final Widget child,
}) extends StatefulWidget {
  /// 查找最近的表单项。控件在 initState 中首次绑定时传 listen: false。
  static FormItem? maybeOf(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<_FormItemScope>()
        : context.getInheritedWidgetOfExactType<_FormItemScope>();
    return scope?.item;
  }

  @override
  State<FormItem> createState() => _FormItemState();
}

class _FormItemState extends State<FormItem> {
  // 退场期间保留上一条消息，动画中途出现新错误时直接切换。
  String? _lastError;

  @override
  Widget build(BuildContext context) {
    final form = Form.configurationOf(context)?.widget;
    final prop = widget.prop;
    final error =
        widget.error ?? (prop == null ? null : Form.maybeOf(context, listen: true, prop: prop)?.errorMessages[prop]);
    final position = widget.labelPosition ?? form?.labelPosition ?? FormLabelPosition.right;
    final horizontal = widget.label != null && position != .top;
    final vars = Div.maybeOf(context);
    Style? resolve(String token, Style? local) => vars?.getVar<Style>(token)?.merge(local) ?? local;

    final errorStyle = resolve(Form.$itemErrorStyle, widget.errorStyle);
    final labelStyle = resolve(Form.$itemLabelStyle, widget.labelStyle);
    final required = widget.required ?? (prop != null && form?.rules?[prop]?.any((r) => r is RequiredFormRule) == true);
    return _FormItemScope(
      item: widget,
      child: Div(
        style: resolve(Form.$itemStyle, widget.style),
        child: Flex(
          direction: horizontal ? .horizontal : .vertical,
          mainAxisSize: .min,
          crossAxisAlignment: horizontal ? .center : .stretch,
          children: [
            if (widget.label case final label?)
              Div(
                style: Style(
                  width: horizontal ? widget.labelWidth ?? form?.labelWidth : null,
                  heightFactor: 1,
                  alignment: position == .right ? Alignment.centerRight : Alignment.centerLeft,
                ).merge(labelStyle),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    if (required)
                      Div(
                        style: Style(color: errorStyle?.color),
                        child: '*',
                      ),
                    Flexible(child: Div(child: '$label${form?.labelSuffix ?? ''}')),
                  ],
                ),
              ),
            // 切换标签方向不替换控件子树，保留焦点和字段注册。
            Expanded(
              flex: horizontal ? 1 : 0,
              child: ElStackView(
                fit: .passthrough,
                children: [
                  widget.child,
                  ElPositioned(top: '100%', left: 0, right: 0, child: _buildError(error, errorStyle)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(String? error, Style? style) {
    final visible = error?.isNotEmpty == true;
    if (visible) _lastError = error;
    if (_lastError == null) return const Div(style: Style(width: 0, height: 0));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: visible ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      curve: const Cubic(.23, 1, .32, 1),
      child: Div(style: style, child: _lastError),
      builder: (context, value, child) {
        if (!visible && value == 0) return const Div(style: Style(width: 0, height: 0));
        return Div(
          style: Style(opacity: value, transform: Transform.scaleY(value), transformOrigin: .topCenter),
          child: child,
        );
      },
    );
  }
}

class _FormItemScope extends InheritedWidget {
  const _FormItemScope({required this.item, required super.child});

  final FormItem item;

  @override
  bool updateShouldNotify(_FormItemScope oldWidget) => item != oldWidget.item;
}
