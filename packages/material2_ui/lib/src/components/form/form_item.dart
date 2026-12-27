import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Form, FormLabelPosition, FormItem;

import '../../theme.dart';
import 'input_appearance.dart';

/// 表单项的共享密度。只调整间距与字号，不参与校验和字段注册。
@immutable
class M2FormItemThemeData {
  const M2FormItemThemeData({this.compact});

  /// 默认 false，紧凑时减小标签字号与行间距。
  final bool? compact;
}

/// Material 2 表单项。基础 [FormItem] 负责标签位置、必填标记、字段作用域和唯一错误槽。
class M2FormItem extends StatelessWidget {
  const M2FormItem({
    super.key,
    this.prop,
    this.label,
    this.labelWidth,
    this.labelPosition,
    this.required,
    this.error,
    this.compact,
    this.style,
    this.labelStyle,
    this.errorStyle,
    required this.child,
  });

  /// 对应 Form.model 的字段名；省略时只提供布局，不接管值。
  final String? prop;

  /// 标签文字。
  final String? label;

  /// 横向标签宽度，省略时继承 Form.labelWidth。
  final double? labelWidth;

  /// 局部标签位置，省略时继承 Form.labelPosition。
  final FormLabelPosition? labelPosition;

  /// 只覆盖必填标记；未传时从 RequiredFormRule 推导。
  final bool? required;

  /// 外部错误优先于表单校验结果；空串隐藏错误。
  final String? error;

  /// 覆盖 M2FormItemThemeData 中的共享密度。
  final bool? compact;

  /// 整体样式。底部间距为错误槽预留一行，多行错误自动撑开。
  final Style? style;

  /// 标签样式，最后合并，不强制覆盖自定义宽度或对齐。
  final Style? labelStyle;

  /// 唯一错误槽的样式，必填标记只复用其颜色。
  final Style? errorStyle;

  /// 支持基础表单协议的输入、选择或任意内容。
  final Widget child;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final vars = Div.of(context);
    final local = style?.resolveEnvironment(context);
    final localTheme = local?.vars?[M2FormItemThemeData] as M2FormItemThemeData?;
    final dense =
        compact ?? localTheme?.compact ?? vars.getVar<M2FormItemThemeData>(M2FormItemThemeData)?.compact ?? false;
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
      style: Style(margin: EdgeInsets.only(bottom: reserve)).merge(vars.getVar<Style>(M2FormItem)).merge(style),
      labelStyle: Style(
        direction: Directionality.of(context),
        alignment: position == .top ? AlignmentDirectional.centerStart : null,
        fontSize: dense ? 12 : 14,
        lineHeight: 1.5,
        padding: position == .top ? EdgeInsets.only(bottom: dense ? 4 : 8) : EdgeInsetsDirectional.only(end: 12),
      ).merge(labelStyle),
      errorStyle: Style(
        fontSize: 12,
        lineHeight: 16 / 12,
        color: errorStyle?.color ?? InputAppearance.errorInk(vars, background: local?.bgColor),
        padding: EdgeInsets.symmetric(vertical: gap),
      ).merge(errorStyle),
      child: child,
    );
  });
}
