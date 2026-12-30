part of 'index.dart';

extension on _ClockState {
  /// M2 明色标题铺满品牌色。按合成色计算次要数字和波纹，避免交互时文字失去对比度。
  ({Color background, Color ink, Color muted, Color tint}) _m2Header(StyleContext vars) {
    final (:background, :surface, :ink) = PickerAppearance.header(vars);
    final muted = AndroidContrast.readableInk(ink.withValues(alpha: .64), surface, contrast: ink);
    // 临界色的标题若直接叠加文字色会冲淡数字，改向另一侧着色。
    final pressed = Color.alphaBlend(ink.withValues(alpha: .16), surface);
    final inverse = ink == vars.black ? vars.white : vars.black;
    final tint = AndroidContrast.isReadable(ink.computeLuminance(), pressed.computeLuminance()) ? ink : inverse;
    return (background: background, ink: ink, muted: muted, tint: tint);
  }

  Style _m2Unit(bool active, Color ink, Color muted, Style focused) {
    return Style(
      userSelect: .none,
      minWidth: 56,
      minHeight: 56,
      alignment: .center,
      color: active ? ink : muted,
      fontSize: 36,
      cursor: SystemMouseCursors.click,
      // 标题和活动单位可能同色，用底线标明当前单位。
      border: active ? .only(borderBottom: .new(borderWidth: 2, borderColor: ink)) : null,
      onFocusVisible: focused,
    );
  }
}
