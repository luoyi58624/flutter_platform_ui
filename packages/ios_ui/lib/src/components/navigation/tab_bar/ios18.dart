part of 'index.dart';

extension on IosBottomTabBarState {
  /// 通栏底色延伸到屏幕边缘，保留顶部发丝线和按压淡化。
  _TabBarSkin _ios18(StyleContext vars, Color active, Color surface, bool contrast) {
    const label = 10.0;
    final inactive =
        widget.itemStyle?.color ?? (contrast ? vars.textColor : Color(vars.isDark ? 0xffaeaeb2 : 0xff74747a));
    return (
      label: label,
      shell: null,
      bar: Style(
        height: 49 + _extraHeight(label),
        bgColor: contrast ? surface : surface.withValues(alpha: .88),
        border: .only(borderTop: .new(borderColor: vars.textColor.withValues(alpha: .22), borderWidth: .5)),
        backdropFilter: contrast ? null : GlassSurface.fallback,
      ).merge(_surface),
      item: _itemStyle(
        active,
        inactive,
        pressed: .new(color: active, iconColor: active, opacity: .58),
      ),
    );
  }
}
