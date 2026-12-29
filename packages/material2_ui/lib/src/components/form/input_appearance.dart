import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show FormItem;
import 'package:material2_ui/src/core.dart';

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../app/components.dart';

/// 文本、数值和后续选择器共用的输入卡面配置。
@immutable
class M2InputThemeData {
  const M2InputThemeData({this.filled, this.compact});

  /// true 使用填充底色与下划线，false 使用描边，默认 false。
  final bool? filled;

  /// 紧凑时采用普通按钮高度与字号，并缩小槽位与正文留白。
  /// 行内数字框默认紧凑，块级数字框和其他字段默认使用块级按钮高度。
  final bool? compact;
}

/// 包内共用的 M2 输入外观，不持有编辑、数值或焦点状态。
class InputAppearance {
  InputAppearance._({required this.field, required this.placeholder, required this.caret, required this.compact});

  final Style field;
  final Style placeholder;
  final CaretStyle caret;
  final bool compact;

  /// 在编辑器根节点创建之前计算附件可用宽度。不能等到根内布局时才挂载正文，
  /// 否则首帧 Editable 尚未接管 padding，外框和文字会各留一次边距。
  double availableWidth(BoxConstraints constraints, TextDirection direction) {
    final box = constraints.deflate(field.margin?.resolve(direction) ?? EdgeInsets.zero);
    final width = Style.resolveLength(field.width, box.maxWidth) ?? box.maxWidth;
    final max = Style.resolveLength(field.maxWidth, box.maxWidth) ?? box.maxWidth;
    return box.constrainWidth(math.min(width, max));
  }

  /// 密度和填充各自继承，局部只切换一项时不覆盖另一项。
  static bool isCompact(
    BuildContext context,
    Map<Object, Object>? vars,
    M2InputThemeData? themeData, {
    bool fallback = false,
  }) =>
      themeData?.compact ??
      (vars?[M2InputThemeData] as M2InputThemeData?)?.compact ??
      Div.of(context).getVar<M2InputThemeData>(M2InputThemeData)?.compact ??
      fallback;

  /// 给正文留出可编辑宽度；极窄时正文和每个操作至少平分可用空间。
  /// 传 reserve: 0 表示已排除正文的独立操作区。
  static double actionWidth(double available, {required int count, bool compact = false, double reserve = 48}) {
    if (count == 0) return 0;
    final cap = math.min(compact ? 36.0 : 48.0, available / (count + (reserve > 0 ? 1 : 0)));
    return math.min(cap, math.max(32.0, (available - reserve) / count));
  }

  /// 分配附属槽前留给正文的最小宽度；极窄时不独占整行。
  static double contentReserve(double width) => math.min(48.0, width / 2);

  /// 前后缀内部的边缘留白与正文间隙。这里只计算留白，不假定自定义组件的实际宽度。
  static ({double edge, double gap}) slotInsets(double width, double padding, {double icon = 0}) {
    final limit = math.min(width < 96 ? 4.0 : double.infinity, (width - icon) / 2);
    return (edge: math.min(limit, padding), gap: math.min(8.0, limit));
  }

  /// 外部错误优先于模型校验；显式空串隐藏错误时，边框与错误槽必须同步。
  static bool hasError(BuildContext context, String? validationError) =>
      (FormItem.maybeOf(context)?.error ?? validationError)?.isNotEmpty == true;

  /// 提示和超限计数落在字段外，按所在卡面计算。只校正品牌默认暗色，保留宿主语义色。
  static Color errorInk(StyleContext vars, {Color? background}) {
    final error = vars.error;
    if (!vars.isDark || error != const M2Components().style.onDark!.vars?[ThemeType.error]) return error;
    final bg = background == null ? vars.currentBgColor : Color.alphaBlend(background, vars.currentBgColor);
    return M2Contrast.readableInk(error, bg);
  }

  /// 解析主题和局部样式；错误只改变描边，不在输入框内创建第二份错误提示。
  static InputAppearance resolve(
    BuildContext context, {
    Style? style,
    M2InputThemeData? themeData,
    bool error = false,
    bool disabled = false,
    bool singleLine = true,
    bool compactByDefault = false,
    int? rows,
  }) {
    final vars = Div.of(context);
    final local = style?.resolveEnvironment(context);
    final localTheme = local?.vars?[M2InputThemeData] as M2InputThemeData?;
    final filled =
        themeData?.filled ?? localTheme?.filled ?? vars.getVar<M2InputThemeData>(M2InputThemeData)?.filled ?? false;
    final ink = local?.color ?? vars.currentColor;
    final muted = ink.withValues(alpha: .38);
    // 静息和聚焦共用一条中心线；只增减线宽，不让描边在过渡中向正文移动。
    final align = local?.border?.align ?? .center;
    Border line(Color color, [double width = 1]) => filled
        ? .only(
            align: align,
            borderBottom: .new(borderColor: color, borderWidth: width),
          )
        : .all(align: align, borderColor: color, borderWidth: width);
    final fill = filled ? ink.withValues(alpha: .06) : const Color(0x00000000);
    final feedback = filled ? M2RippleExt.feedback(ink, hoverOpacity: .08) : null;
    final primary = vars.primary;
    var normal = error ? vars.error : ink.withValues(alpha: filled ? .60 : .38);
    var active = primary;
    var hint = disabled ? muted : ink.withValues(alpha: .54);
    if (!disabled) {
      // 填充底悬停时更接近前景色。亮色白卡上原 .54 提示和 .38 细线也会过淡，
      // 用实际合成底校正默认色；显式的边框与提示样式仍在最后合并。
      final surface = Color.alphaBlend(local?.bgColor ?? feedback?.onHover?.bgColor ?? fill, vars.currentBgColor);
      final luminance = surface.computeLuminance();
      final style = ComponentProvider.of(context).style;
      final defaults = (vars.isDark ? style.onDark! : style).vars!;
      if (!error || normal == defaults[ThemeType.error]) {
        normal = M2Contrast.readableInk(normal, surface, luminance: luminance, minimum: 3);
      }
      if (primary == defaults[ThemeType.primary]) {
        active = M2Contrast.readableInk(primary, surface, luminance: luminance, minimum: 3);
      }
      hint = M2Contrast.readableInk(hint, surface, luminance: luminance);
    }
    final focused = Style(border: line(error ? normal : active, 2));
    final inactive = Style(
      opacity: 1,
      color: muted,
      iconColor: muted,
      border: line(ink.withValues(alpha: .12)),
      cursor: SystemMouseCursors.forbidden,
    );
    final buttons = vars.getVar<ButtonThemeData>(Tokens.button)!.merge(local?.vars?[Tokens.button] as ButtonThemeData?);
    final compact = isCompact(context, local?.vars, themeData, fallback: compactByDefault);
    final height = compact ? buttons.height! : buttons.blockHeight!;
    final fontSize = compact ? buttons.fontSize! : 16.0;
    final leading = compact ? 20 / 14 : 1.5;
    final padding =
        local?.padding ??
        EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: singleLine
              ? 0
              : compact
              ? 8
              : 16,
        );
    // 默认字号时与对应的按钮同高；放大文字时给光标和固定行高的正文留出空间。
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final lineHeight = scaler.scale(local?.fontSize ?? fontSize) * (local?.lineHeight ?? leading);
    final fixedHeight = singleLine
        ? math.max(height, lineHeight + (compact ? 16 : 20))
        : rows == null
        ? null
        : rows * lineHeight + padding.resolve(Directionality.of(context)).vertical;
    final field = Style(
      direction: Directionality.maybeOf(context),
      width: '100%',
      minHeight: height,
      height: fixedHeight,
      // 编辑器在松约束下只取自然行高；让无附件的正文与带附件的整行都在实际外框内居中。
      alignment: singleLine ? AlignmentDirectional.centerStart : null,
      // 日期、时间等触发器会将固定高度改为最小高度；对齐时仍应按内容收缩，不填满父级。
      heightFactor: singleLine ? 1 : null,
      padding: padding,
      borderRadius: filled ? BorderRadius.vertical(top: Radius.circular(4)) : BorderRadius.circular(4),
      bgColor: fill,
      color: ink,
      iconColor: ink.withValues(alpha: .60),
      iconSize: compact ? 20 : 24,
      fontSize: fontSize,
      lineHeight: leading,
      border: line(normal),
      clipBehavior: singleLine ? .none : .antiAlias,
      onHover: .new(border: line(error ? normal : ink), onFocusWithin: focused),
      onFocus: focused,
      onFocusWithin: focused,
      onDisabled: inactive,
      transition: [
        .fields({.border, .bgColor}, .new(milliseconds: 150)),
      ],
    ).merge(feedback).merge(disabled ? inactive : null).merge(style);
    return InputAppearance._(
      compact: compact,
      field: field,
      placeholder: Style(color: hint),
      caret: CaretStyle(color: active),
    );
  }
}
