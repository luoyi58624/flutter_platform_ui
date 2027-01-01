import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PickerFieldState, PickerSession;
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

import '../../commons/contrast.dart';
import '../feedback/dialog/index.dart';
import '../feedback/dialog_confirm/index.dart';
import 'input/index.dart' show InputAppearance;

/// 日期和时间选择器共用的外观，焦点/键盘/语义由基础字段建立。
abstract final class PickerAppearance {
  /// 明色标题保留品牌色（含透明度），暗色使用卡面；文字以合成后的背景为准。
  static ({Color background, Color surface, Color ink}) header(StyleContext vars) {
    final background = vars.isDark ? vars.cardColor : vars.primary;
    final surface = Color.alphaBlend(background, vars.currentBgColor);
    return (background: background, surface: surface, ink: onColor(surface));
  }

  /// 选择圆点与标题共用黑白前景判定，不能根据未合成的半透明主色直接判断。
  static Color onColor(Color surface) => AndroidContrast.prefersBlack(surface.computeLuminance()) ? black : white;

  /// 日期与时间共用确认栏、路由与滚动区；横屏放得下时才把日期标题移到侧边。
  static Future<bool> show<T extends Object>(
    BuildContext context,
    PickerFieldState<T> field,
    PickerSession<T> session, {
    Widget Function(BuildContext, T)? sideHeader,
  }) async {
    final widget = field.widget;
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    final zh = Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
    final body = Scroll(
      primary: false,
      builder: (_, viewport) => LayoutBuilder(
        builder: (context, box) {
          final layout = PickerViewport(box, child: viewport);
          if (sideHeader == null) return layout;
          return Row(
            children: [
              if (layout.side)
                SizedBox(
                  width: (box.maxWidth - 304).clamp(0.0, 152.0),
                  height: box.maxHeight.clamp(0.0, 340.0),
                  child: session.build(sideHeader),
                ),
              Expanded(child: layout),
            ],
          );
        },
      ),
      children: [session.build((context, _) => field.buildPanel(context, session))],
    );
    return await AndroidDialog.show<bool>(
          context,
          builder: (context) {
            final size = MediaQuery.sizeOf(context);
            final wide = sideHeader != null && size.width > size.height && size.height < 520;
            return AndroidDialogConfirm(
              style: .new(
                maxWidth: wide
                    ? 480
                    : context.useM3 && sideHeader != null
                    ? 360
                    : 328,
              ),
              cancelText: widget.cancelText ?? labels?.cancelButtonLabel ?? (zh ? '取消' : 'CANCEL'),
              confirmText: widget.confirmText ?? labels?.okButtonLabel ?? (zh ? '确定' : 'OK'),
              child: body,
            );
          },
        ) ==
        true;
  }

  static Widget build<T extends Object>(BuildContext context, PickerFieldState<T> state, {required Object icon}) {
    final style = state.widget.style;
    final themeData = style?.vars?[Tokens.input] as InputThemeData?;
    final appearance = InputAppearance.of(context, themeData).resolve(
      context,
      style: style,
      error: InputAppearance.hasError(context, state.validationError),
      disabled: state.widget.disabled || !state.hasCandidates,
    );
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final field = appearance.style!;
    final minHeight = field.minHeight;
    final size = scaler.scale(field.fontSize ?? 16);
    final height = math.max(
      minHeight is num ? minHeight.toDouble() : 44,
      scaler.scale((field.fontSize ?? 16) * (field.lineHeight ?? 1.5)) + 20,
    );
    final label = Div(
      style: const Style(
        maxLines: 1,
        textOverflow: .ellipsis,
      ).merge(state.value == null ? appearance.placeholderStyle : null),
      child: state.displayText,
    );
    return state.buildTrigger(
      context,
      style: field.copyWith(width: 200, height: null, minHeight: height).merge(style),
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
                        child: Div(
                          style: .new(
                            // 数字自身是 LTR，默认由外层按字段方向定位；指定 textAlign 时仍交给文本布局。
                            minWidth: field.textAlign == null ? 0 : box.maxWidth,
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

/// 滚动内容本身高度无界，使用扣除键盘与操作区后的可见尺寸。
class const PickerViewport(final BoxConstraints box, {super.key, required super.child}) extends InheritedWidget {
  bool get side => box.maxWidth >= 416 && box.maxHeight < 440;

  @override
  bool updateShouldNotify(PickerViewport oldWidget) => box != oldWidget.box;
}
