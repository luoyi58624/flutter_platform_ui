import '../../official_widgets.dart';
import '../div/index.dart' show ElStyle, ElTransform, ElView;
import '../stack/index.dart' show ElPositioned, ElStackView;

import 'index.dart';

/// 将控件绑定到表单字段；不在 [ElForm] 内时仍可显示标签和外部错误。
class const ElFormItem({
  super.key,

  /// 对应 [ElForm.model] 的字段名。省略时子控件不接管表单值。
  final String? prop,
  final String? label,
  final double? labelWidth,
  final ElFormLabelPosition? labelPosition,

  /// 只控制必填标记，省略时从字段规则推导。
  final bool? required,

  /// 非 null 时优先于表单校验结果，空串隐藏错误。
  final String? error,

  /// 实例样式覆盖 [ElForm.$itemStyle] 中的同名属性。
  final ElStyle? style,

  /// 标签样式，覆盖 [ElForm.$itemLabelStyle]。
  final ElStyle? labelStyle,

  /// 提示样式，覆盖 [ElForm.$itemErrorStyle]。必填标记只复用其颜色。
  final ElStyle? errorStyle,
  required final Widget child,
}) extends StatefulWidget {
  /// 查找最近的表单项。控件在 initState 中首次绑定时传 listen: false。
  static ElFormItem? maybeOf(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<_FormItemScope>()
        : context.getInheritedWidgetOfExactType<_FormItemScope>();
    return scope?.item;
  }

  @override
  State<ElFormItem> createState() => _ElFormItemState();
}

class _ElFormItemState extends State<ElFormItem> {
  // 退场期间保留上一条消息，动画中途出现新错误时直接切换。
  String? _lastError;

  @override
  Widget build(BuildContext context) {
    final form = ElForm.configurationOf(context)?.widget;
    final prop = widget.prop;
    final error =
        widget.error ?? (prop == null ? null : ElForm.maybeOf(context, listen: true, prop: prop)?.errorMessages[prop]);
    final position = widget.labelPosition ?? form?.labelPosition ?? ElFormLabelPosition.right;
    final horizontal = widget.label != null && position != .top;
    final vars = ElView.maybeOf(context);
    ElStyle? resolve(String token, ElStyle? local) => vars?.getVar<ElStyle>(token)?.merge(local) ?? local;

    final errorStyle = resolve(ElForm.$itemErrorStyle, widget.errorStyle);
    final labelStyle = resolve(ElForm.$itemLabelStyle, widget.labelStyle);
    final required =
        widget.required ?? (prop != null && form?.rules?[prop]?.any((r) => r is ElRequiredFormRule) == true);
    return _FormItemScope(
      item: widget,
      child: ElView(
        style: resolve(ElForm.$itemStyle, widget.style),
        child: Flex(
          direction: horizontal ? .horizontal : .vertical,
          mainAxisSize: .min,
          crossAxisAlignment: horizontal ? .center : .stretch,
          children: [
            if (widget.label case final label?)
              ElView(
                style: ElStyle(
                  width: horizontal ? widget.labelWidth ?? form?.labelWidth : null,
                  heightFactor: 1,
                  alignment: position == .right ? Alignment.centerRight : Alignment.centerLeft,
                ).merge(labelStyle),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    if (required)
                      ElView(
                        style: ElStyle(color: errorStyle?.color),
                        child: '*',
                      ),
                    Flexible(child: ElView(child: '$label${form?.labelSuffix ?? ''}')),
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

  Widget _buildError(String? error, ElStyle? style) {
    final visible = error?.isNotEmpty == true;
    if (visible) _lastError = error;
    if (_lastError == null) return const ElView(style: ElStyle(width: 0, height: 0));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: visible ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      curve: const Cubic(.23, 1, .32, 1),
      child: ElView(style: style, child: _lastError),
      builder: (context, value, child) {
        if (!visible && value == 0) return const ElView(style: ElStyle(width: 0, height: 0));
        return ElView(
          style: ElStyle(opacity: value, transform: ElTransform.scaleY(value), transformOrigin: .topCenter),
          child: child,
        );
      },
    );
  }
}

class _FormItemScope extends InheritedWidget {
  const _FormItemScope({required this.item, required super.child});

  final ElFormItem item;

  @override
  bool updateShouldNotify(_FormItemScope oldWidget) => item != oldWidget.item;
}
