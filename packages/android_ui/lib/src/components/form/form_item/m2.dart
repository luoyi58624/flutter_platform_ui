part of 'index.dart';

extension on AndroidFormItem {
  Widget _buildM2(BuildContext context) {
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
      required: this.required,
      error: error,
      growForError: true,
      style: Style(margin: .only(bottom: reserve)).merge(local),
      labelStyle: Style(
        direction: Directionality.of(context),
        alignment: position == .top ? AlignmentDirectional.centerStart : null,
        fontSize: dense ? 12 : 14,
        lineHeight: 1.5,
        padding: position == .top ? EdgeInsets.only(bottom: dense ? 4 : 8) : EdgeInsetsDirectional.only(end: 12),
      ).merge(theme?.labelStyle).merge(labelStyle),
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
