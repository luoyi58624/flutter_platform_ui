import 'dart:ui' show Color;

/// 品牌内部的前景色校正。背景须先和所在容器合成，前景透明度在每次比较时参与计算。
abstract final class AndroidContrast {
  /// 黑、白与底色的对比度在 (L + .05)² = .0525 时相同。
  static bool prefersBlack(double luminance) => luminance >= .17912878475;

  /// 用已算好的相对亮度判断，便于复用同一表面的计算结果。
  static bool isReadable(double a, double b, {double minimum = 4.5}) =>
      a > b ? a + .05 >= (b + .05) * minimum : b + .05 >= (a + .05) * minimum;

  /// 加载环与按压余波共享同一份底色亮度。波纹往远离环色的方向加深，退场时不吞没进度。
  static ({Color ring, Color wave}) loadingColors(Color ink, Color surface, {Color? explicit}) {
    final luminance = surface.computeLuminance();
    return (
      ring: explicit ?? readableInk(ink, surface, luminance: luminance, minimum: 3),
      wave: prefersBlack(luminance) ? const Color(0xffffffff) : const Color(0xff000000),
    );
  }

  /// 优先保留原色，仅对不足的颜色朝黑或白逐档调整。文字默认为 4.5，控件边界和指示器可传 3。
  static Color readableInk(Color ink, Color surface, {double? luminance, Color? contrast, double minimum = 4.5}) {
    final bg = luminance ?? surface.computeLuminance();
    if (isReadable(Color.alphaBlend(ink, surface).computeLuminance(), bg, minimum: minimum)) return ink;
    final target = contrast ?? (prefersBlack(bg) ? const Color(0xff000000) : const Color(0xffffffff));
    for (final amount in const [.16, .32, .48, .64, .8]) {
      final tone = Color.lerp(ink, target, amount)!;
      if (isReadable(Color.alphaBlend(tone, surface).computeLuminance(), bg, minimum: minimum)) return tone;
    }
    return target;
  }
}
