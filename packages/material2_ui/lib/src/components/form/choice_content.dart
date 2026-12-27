import 'package:material2_ui/src/core.dart';

/// 单选与复选共用的标记和文字排版。交互与读屏始终属于外层的同一个控件。
abstract final class ChoiceContent {
  /// 热区、鼠标和起边对齐使用同一份默认样式。显式方向和局部样式仍然优先。
  static Style surface(BuildContext context, {required bool disabled, Style? theme, Style? style}) => Style(
    minWidth: 48,
    minHeight: 48,
    widthFactor: 1,
    heightFactor: 1,
    direction: Directionality.maybeOf(context),
    alignment: .center,
    clipBehavior: .none,
    userSelect: .none,
    cursor: disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
  ).merge(theme).merge(style);

  /// 只缩小容纳不下的标记，不缩放同一点击区内的文字，也不在布局时重建子树。
  static Widget build(
    BuildContext context, {
    required GlobalKey marker,
    required double diameter,
    required Object glyph,
    required double iconSize,
    required bool checked,
    required bool disabled,
    required Object? label,
    required Style? labelStyle,
  }) {
    final theme = Div.of(context);
    final accent = theme.secondary;
    final ink = theme.currentColor;
    final indicator = FittedBox(
      fit: .scaleDown,
      child: Div(
        key: marker,
        style: Style(
          width: diameter,
          height: diameter,
          alignment: .center,
          borderRadius: .circular(diameter / 2),
          bgColor: accent.withValues(alpha: !disabled && (theme.hasHover || theme.hasFocusVisible) ? .08 : 0),
          outline: theme.hasFocusVisible ? Outline(outlineColor: accent, outlineWidth: 2) : null,
          iconSize: iconSize,
          iconColor: disabled
              ? ink.withValues(alpha: .38)
              : checked
              ? accent
              : ink.withValues(alpha: .54),
        ),
        child: glyph,
      ),
    );
    if (label == null) return indicator;
    final text = Style(fontSize: 14, color: disabled ? ink.withValues(alpha: .38) : ink).merge(labelStyle);
    final em = MediaQuery.textScalerOf(context).scale(text.fontSize ?? 14);
    // 圆形焦点环向外绘制 2 像素，同行与换行都要和文字留出间隔。
    const gap = 6.0;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      alignment: .center,
      crossAxisAlignment: .center,
      children: [
        indicator,
        ConstraintsTransformBox(
          // 常规宽度保留标记旁的多行文字；连一个字都放不下时才换到下一行。
          constraintsTransform: (box) {
            final room = box.maxWidth - diameter - gap;
            return room >= em ? box.copyWith(maxWidth: room) : box;
          },
          child: Div(style: text, child: label),
        ),
      ],
    );
  }
}
