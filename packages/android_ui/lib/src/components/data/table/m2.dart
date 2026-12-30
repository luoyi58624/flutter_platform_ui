part of 'index.dart';

extension on StyleContext {
  (Style, Style) _m2Rows() {
    final row = Style(
      onSelected: Style(bgColor: primary.withValues(alpha: .06))
          .merge(AndroidRippleExt.feedback(primary, hoverOpacity: .10)),
    ).merge(AndroidRippleExt.feedback(currentColor));
    final current = Style(
      color: primary,
      iconColor: primary,
      bgColor: primary.withValues(alpha: .08),
      onFocusVisible: .new(bgColor: primary.withValues(alpha: .16)),
    ).merge(AndroidRippleExt.feedback(primary, hoverOpacity: .12, pressOpacity: .20));
    return (row, current);
  }
}
