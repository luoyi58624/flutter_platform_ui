part of 'index.dart';

/// M2 菜单按海拔抬亮暗色卡面。
extension AndroidMenuElevation on StyleContext {
  /// 暗色菜单叠在同色卡片上时，单靠黑色投影看不出边界。只抬亮默认的不透明暗色卡面。
  /// 卡片自身已有海拔，额外的白色层随菜单海拔渐进，在默认 8 级时为 10%。
  Color? get elevatedMenuSurface {
    final base = cardColor;
    if (!isDark || base.a < 1 || !base.isDark) return null;
    return Color.alphaBlend(white.withValues(alpha: .1), base);
  }
}
