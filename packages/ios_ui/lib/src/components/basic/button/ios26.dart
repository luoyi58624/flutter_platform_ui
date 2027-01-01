part of 'index.dart';

extension on IosButtonState {
  /// 玻璃按钮按下时向触点聚光；减少动态效果时保留静态材质。
  Style _ios26(
    StyleContext vars, {
    required bool capsule,
    required bool glass,
    required bool reduceMotion,
    required bool track,
  }) {
    final style = widget.style;
    final filled = _filled;
    final accent = vars.getColor(widget.type ?? ThemeType.primary);
    final surface = _surface(vars, normalInk: widget.type == null ? vars.textColor : accent, fillDisabled: true);
    final dark = vars.isDark;
    // 普通玻璃透出底层颜色，强调玻璃保留接近实色的色调，保证白色内容清晰。
    final fill = filled ? accent : vars.cardColor;
    final tint = filled ? .94 : (dark ? .56 : .46);
    final background = glass ? fill.withValues(alpha: fill.a * tint) : fill;
    final pressed = Color.alphaBlend(.new(dark ? 0x26ffffff : 0x18000000), style?.bgColor ?? background);
    final filter = capsule && style?.borderRadius == null ? glassFilter : GlassSurface.fallback;
    final feedback = surface.copyWith(
      bgColor: background,
      backdropFilter: glass ? filter : null,
      boxShadow: glass ? GlassSurface.reflections : null,
      transition: track ? const <TransitionStyle>[.field(.gradient, .new(milliseconds: 150), Curves.easeOut)] : null,
      onTap: Style(
        bgColor: pressed,
        gradient: track ? GlassSurface.glow(_light, dark: dark) : null,
      ),
    );
    return reduceMotion
        ? feedback
        : feedback.withTapScale(scale: 1.04, duration: const .new(milliseconds: 175), curve: Curves.easeOutBack);
  }
}
