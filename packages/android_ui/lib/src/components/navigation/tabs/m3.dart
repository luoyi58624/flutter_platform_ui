part of 'index.dart';

extension<T> on AndroidTabs<T> {
  Style _m3Style(BuildContext context, TabItemState<T> tab) {
    final vars = Div.of(context);
    final ink = Color.lerp(vars.iconColor, vars.primary, tab.progress)!;
    return Style(
      padding: .symmetric(horizontal: 16),
      fontSize: 14,
      fontWeight: .w500,
      lineHeight: 20 / 14,
      letterSpacing: .1,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      color: ink,
      iconColor: ink,
      border: .only(borderBottom: .new(borderWidth: 1, borderColor: vars.dividerColor)),
      onFocusVisible: .new(bgColor: ink.withValues(alpha: .10)),
      onDisabled: const .new(opacity: .38),
    );
  }

  /// M3 短指示器上沿为圆角，下沿与分隔线齐平。
  TabIndicator _m3Indicator(Color color) => (canvas, bounds) {
    final width = (bounds.width / 2).clamp(24.0, 72.0);
    final bar = Rect.fromLTWH(bounds.center.dx - width / 2, bounds.bottom - 3, width, 3);
    canvas.drawRRect(
      .fromRectAndCorners(bar, topLeft: const .circular(3), topRight: const .circular(3)),
      Paint()..color = color,
    );
  };
}
