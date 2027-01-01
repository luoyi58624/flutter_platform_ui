part of 'index.dart';

extension on IosBottomTabBarState {
  /// 外壳承担背景采样；把内边距交给标签栏，使透镜和真实命中范围对齐。
  _TabBarSkin _ios26(StyleContext vars, Color active, Color surface, bool contrast, List<TransitionStyle>? transition) {
    const label = 11.0;
    final rail = Style(
      height: 62 + _extraHeight(label),
      padding: const .all(4),
      bgColor: contrast ? surface : surface.withValues(alpha: .72),
      borderRadius: .circular(999),
      backdropFilter: contrast ? null : (needsLens ? glassFilter : GlassSurface.fallback),
      boxShadow: contrast ? null : GlassSurface.reflections,
    ).merge(_surface);
    return (
      label: label,
      shell: rail.copyWith(padding: null),
      bar: .new(height: '100%', padding: rail.padding),
      item: _itemStyle(
        active,
        widget.itemStyle?.color ?? vars.textColor,
        radius: 999,
        pressed: .new(color: active, iconColor: active, transform: transition != null ? .scale(1.055) : null),
        transition: transition,
      ),
    );
  }

  /// 浮动胶囊只占内容高度，系统底部手势区由外层消费一次。
  Widget _floating(Style shell, Widget child) => SafeArea(
    top: false,
    minimum: const .fromLTRB(12, 6, 12, 8),
    child: Div(style: shell, child: child),
  );
}
