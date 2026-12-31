part of 'index.dart';

extension on CupertinoButtonState {
  /// 玻璃按钮按下时向触点聚光；减少动态效果时保留静态材质。
  Style _ios26(
    StyleContext vars,
    Style? theme, {
    required bool glass,
    required bool reduceMotion,
    required bool track,
  }) {
    final surface = _surface(vars, theme, normalInk: vars.textColor, normalWeight: .w500, fillDisabled: true);
    final style = widget.style;
    final filled = _filled;
    final accent = vars.getThemeColor(widget.type ?? .primary);
    final dark = vars.isDark;
    // 普通玻璃透出底层颜色，强调玻璃保留接近实色的色调，保证白色内容清晰。
    final fill = filled ? accent : vars.cardColor;
    final tint = filled ? .94 : (dark ? .56 : .46);
    final background = glass ? fill.withValues(alpha: fill.a * tint) : fill;
    final pressed = Color.alphaBlend(.new(dark ? 0x26ffffff : 0x18000000), style?.bgColor ?? background);
    final capsule = style?.borderRadius == null && theme?.borderRadius == BorderRadius.circular(999);
    final filter = capsule ? glassFilter : GlassSurface.fallback;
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
