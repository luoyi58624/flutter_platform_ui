import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show FormItemState, FormLabelPosition;

import '../input/index.dart' show InputAppearance;

/// M2 与 M3 共用一行错误预留，标签和字号按版本、密度变化。
class AndroidFormItemState extends FormItemState {
  @override
  FormItemThemeData buildDefaultStyle(FormLabelPosition position) {
    final base = super.buildDefaultStyle(position);
    final m3 = context.useM3;
    // 同一处 AndroidInputThemeData.compact 控制标签、错误预留和后代输入框。
    final local = base.style?.vars?[Tokens.input] as InputThemeData?;
    final dense = InputAppearance.of(context, local).compact ?? false;
    final top = position == .top;
    final gap = dense ? 2.0 : 4.0;
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final reserve = (scaler.scale(12) * 16 / 12).ceilToDouble() + 2 * gap;
    final style = Style(margin: .only(bottom: reserve)).merge(base.style);
    return .new(
      style: style,
      labelStyle: Style(
        direction: Directionality.of(context),
        alignment: top ? AlignmentDirectional.centerStart : null,
        color: m3 ? Div.of(context).iconColor : null,
        fontSize: dense ? 12 : 14,
        lineHeight: !m3
            ? 1.5
            : dense
            ? 16 / 12
            : 20 / 14,
        letterSpacing: !m3
            ? null
            : dense
            ? .4
            : .1,
        fontWeight: m3 ? .w500 : null,
        padding: top
            ? m3
                  ? EdgeInsetsDirectional.only(start: 16, bottom: dense ? 4 : 8)
                  : EdgeInsets.only(bottom: dense ? 4 : 8)
            : const EdgeInsetsDirectional.only(end: 12),
      ).merge(base.labelStyle),
      errorStyle: Style(
        fontSize: 12,
        lineHeight: 16 / 12,
        color: InputAppearance.errorInk(context, background: style.bgColor),
        padding: .symmetric(vertical: gap),
      ).merge(base.errorStyle),
    );
  }
}
