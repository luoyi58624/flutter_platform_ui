part of 'index.dart';

extension<T> on AndroidTabs<T> {
  /// 文字与底部 2 像素指示线共享主色，禁用前景独立弱化而不整体降低透明度。
  Style _style(BuildContext context, TabItemState<T> tab) {
    final vars = Div.of(context);
    final ink = Color.lerp(vars.currentColor.withValues(alpha: .60), vars.primary, tab.progress)!;
    return Style(
      padding: .symmetric(horizontal: 16),
      fontSize: 14,
      fontWeight: .w500,
      letterSpacing: 1.25,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      color: ink,
      iconColor: ink,
      onFocusVisible: .new(bgColor: vars.currentColor.withValues(alpha: .12)),
      onDisabled: .new(
        color: vars.currentColor.withValues(alpha: .38),
        iconColor: vars.currentColor.withValues(alpha: .38),
        opacity: 1,
      ),
    );
  }

  TabIndicator _m2Indicator(Color color) => (canvas, bounds) {
    canvas.drawRect(.fromLTWH(bounds.left, bounds.bottom - 2, bounds.width, 2), Paint()..color = color);
  };
}
