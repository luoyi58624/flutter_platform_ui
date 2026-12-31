part of 'index.dart';

extension on StyleContext {
  /// 行选择和键盘当前行共用容器色；仅当前行额外显示焦点轮廓。
  (Style, Style) _m3Rows() {
    final active = Style(color: onSecondaryContainer, iconColor: onSecondaryContainer, bgColor: secondaryContainer)
        .merge(
          AndroidRippleExt.feedback(
            onSecondaryContainer,
            hoverOpacity: .08,
            pressOpacity: .10,
            background: secondaryContainer,
          ),
        );
    final row = Style(onSelected: active).merge(AndroidRippleExt.feedback(currentColor, hoverOpacity: .08));
    return (
      row,
      active.copyWith(
        onFocusVisible: Style(outline: .new(outlineColor: primary, outlineWidth: 2, outlineOffset: -2)),
      ),
    );
  }
}
