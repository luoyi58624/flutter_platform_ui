import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Form, FormLabelPosition, FormItem;

import '../input/index.dart' show InputAppearance;

part 'm2.dart';
part 'm3.dart';

/// Material 表单项。基础 [FormItem] 负责标签位置、必填标记、字段作用域和唯一错误槽。
class const AndroidFormItem({
  super.key,
  final String? prop,
  final String? label,
  final double? labelWidth,
  final FormLabelPosition? labelPosition,
  final bool? required,
  final String? error,

  /// 覆盖 [Tokens.formItem] 的默认密度。
  final bool? compact,
  final Style? style,
  final Style? labelStyle,
  final Style? errorStyle,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final theme = vars.getVar<FormItemThemeData>(Tokens.formItem);
    final local = theme?.style?.merge(style) ?? style;
    final dense = compact ?? theme?.compact ?? false;
    final position = labelPosition ?? Form.configurationOf(context)?.widget.labelPosition ?? FormLabelPosition.right;
    // 预留完整的一行，字号放大后也不因出现短错误而推移下一项；换行时保留相同的上下间距。
    final gap = dense ? 2.0 : 4.0;
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final reserve = (scaler.scale(12) * 16 / 12).ceilToDouble() + 2 * gap;
    return FormItem(
      prop: prop,
      label: label,
      labelWidth: labelWidth,
      labelPosition: labelPosition,
      required: required,
      error: error,
      growForError: true,
      style: Style(margin: .only(bottom: reserve)).merge(local),
      labelStyle: (context.useM3 ? _m3Label(context, dense, position) : _m2Label(context, dense, position))
          .merge(theme?.labelStyle)
          .merge(labelStyle),
      errorStyle: Style(
        fontSize: 12,
        lineHeight: 16 / 12,
        color: errorStyle?.color ?? InputAppearance.errorInk(context, background: local?.bgColor),
        padding: .symmetric(vertical: gap),
      ).merge(theme?.errorStyle).merge(errorStyle),
      child: child,
    );
  }
}
