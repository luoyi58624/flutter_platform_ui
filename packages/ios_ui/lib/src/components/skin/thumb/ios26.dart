part of 'index.dart';

/// iOS 26 的轨道和滑钮几何。拖动行程和绘制尺寸取自同一组值。
const ThumbMetrics _ios26 = (
  switchTrack: .new(64, 28),
  switchThumb: .new(38, 24),
  sliderThumb: .new(38, 24),
  liftX: .16,
  liftY: .23,
);

extension on _ThumbState {
  /// 按压时逐渐透出轨道，光源沿实际移动方向扫过玻璃。
  _ThumbMaterial _litMaterial(bool dark, Alignment light, double lift) {
    final tint = Color(dark ? 0x20ffffff : 0x32ffffff);
    return (
      fill: Color.lerp(const .new(0xffffffff), tint, lift.clamp(0, 1)),
      filter: glassFilter,
      gradient: GlassSurface.glow(light, dark: dark, lift: lift),
      shadow: GlassSurface.reflections,
    );
  }
}
