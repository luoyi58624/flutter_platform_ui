import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PickerFieldState;
import 'package:flutter/widgets.dart' show ConstrainedBox;

import '../../commons/contrast.dart';
import 'input_appearance.dart';

/// 日期和时间选择器共用的外观，焦点/键盘/语义由基础字段建立。
abstract final class PickerAppearance {
  /// 明色标题保留品牌色（含透明度），暗色使用卡面；文字以合成后的背景为准。
  static ({Color background, Color surface, Color ink}) header(StyleContext vars) {
    final background = vars.isDark ? vars.cardColor : vars.primary;
    final surface = Color.alphaBlend(background, vars.currentBgColor);
    return (background: background, surface: surface, ink: onColor(vars, surface));
  }

  /// 选择圆点与标题共用黑白前景判定，不能根据未合成的半透明主色直接判断。
  static Color onColor(StyleContext vars, Color surface) =>
      M2Contrast.prefersBlack(surface.computeLuminance()) ? vars.black : vars.white;

  static Widget build<T extends Object>(
    BuildContext context,
    PickerFieldState<T> state, {
    required Object icon,
    Style? style,
    M2InputThemeData? themeData,
    bool error = false,
  }) {
    final appearance = InputAppearance.resolve(
      context,
      style: style,
      themeData: themeData,
      error: error || InputAppearance.hasError(context, state.validationError),
      disabled: state.widget.disabled || !state.hasCandidates,
    );
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final minHeight = appearance.field.minHeight;
    final size = scaler.scale(appearance.field.fontSize ?? 16);
    final height = math.max(
      minHeight is num ? minHeight.toDouble() : 44,
      scaler.scale((appearance.field.fontSize ?? 16) * (appearance.field.lineHeight ?? 1.5)) + 20,
    );
    final label = Div(
      style: const Style(
        maxLines: 1,
        textOverflow: .ellipsis,
      ).merge(state.value == null ? appearance.placeholder : null),
      child: state.displayText,
    );
    return state.buildTrigger(
      context,
      style: appearance.field.copyWith(width: 200, height: null, minHeight: height).merge(style),
      child: ExcludeSemantics(
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              // 日期与秒数的差异在末尾。只有已选值放不下时才缩小；
              // 最多退到 14，极窄仍省略而不是缩成一条线，外层语义始终保留完整值。
              child: state.value == null || size <= 14
                  ? label
                  : LayoutBuilder(
                      builder: (context, box) => FittedBox(
                        fit: .scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            // 数字自身是 LTR，默认由外层按字段方向定位；指定 textAlign 时仍交给文本布局。
                            minWidth: appearance.field.textAlign == null ? 0 : box.maxWidth,
                            maxWidth: box.maxWidth * size / 14,
                          ),
                          child: label,
                        ),
                      ),
                    ),
            ),
            Div(child: icon),
          ],
        ),
      ),
    );
  }
}
