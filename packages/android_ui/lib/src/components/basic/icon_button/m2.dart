part of 'index.dart';

extension on AndroidIconButton {
  /// 顶栏只拉高外层热区，悬停和键盘焦点仍绘制在图标周围的圆形表面上。
  Widget _buildFace(BuildContext context, Color? ink) {
    final state = Div.of(context);
    final size = state.removeHitPadding ? null : 48.0;
    final focused = state.hasFocusVisible;
    final highlight = !disabled && !loading && focused;
    final glyph = icon;
    return Div(
      style: .new(
        width: size,
        height: size,
        alignment: .center,
        widthFactor: 1,
        heightFactor: 1,
        borderRadius: .circular(24),
        bgColor: highlight ? (ink ?? state.currentColor).withValues(alpha: .12) : null,
      ),
      child: Div(style: loading ? const .new(opacity: 0) : null, child: glyph is IconData ? Icon(glyph) : glyph),
    );
  }

  /// 键盘聚焦的 12% 反馈与 25% 波纹叠加后是 34%。仅在临界底色上减弱按压，不改变半径。
  double _pressOpacity(Color ink, Color fill) {
    final held = Color.alphaBlend(ink.withValues(alpha: .34), fill);
    final visible = ink.a == 1 ? ink : Color.alphaBlend(ink, held);
    return AndroidContrast.isReadable(visible.computeLuminance(), held.computeLuminance(), minimum: 3.1) ? .25 : .10;
  }

  /// 与原禁用图标的视觉颜色一致，只有对比度不足时才调整。
  ({Color ring, Color wave}) _loadingColors(Style? custom, Color ink, Color surface) {
    final explicit = custom?.iconColor ?? custom?.color ?? (custom?.opacity != null ? ink : null);
    return AndroidContrast.loadingColors(ink.withValues(alpha: ink.a * .38), surface, explicit: explicit);
  }
}
