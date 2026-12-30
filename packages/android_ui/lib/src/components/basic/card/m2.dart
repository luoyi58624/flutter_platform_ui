part of 'index.dart';

extension on AndroidCard {
  /// 半透明卡面按叠在当前底色上的实际颜色选择前景，嵌套组件也使用这个合成结果。
  Style _surface(StyleContext theme, Style? local, bool active) {
    final bg = local?.bgColor ?? (variant == .text ? null : theme.cardColor);
    final surface = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    var ink = local?.color ?? (bg == null ? theme.currentColor : theme.textColor);
    if (local?.color == null && bg != null && ink.isDark == surface.isDark) {
      ink = surface.isDark ? theme.white : theme.black;
    }
    final raised = variant == .base;
    return Style(
      width: '100%',
      bgColor: bg,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink, if (bg != null) Tokens.currentBgColor: surface},
      borderRadius: local?.clipPath == null ? .circular(8) : null,
      clipBehavior: .antiAlias,
      border: variant == .outline ? Border.all(borderColor: ink.withValues(alpha: .12)) : null,
      boxShadow: raised ? AndroidShadow.card : null,
      cursor: active ? SystemMouseCursors.click : null,
      userSelect: active ? .none : null,
      onHover: active && raised && local?.boxShadow == null ? .new(boxShadow: AndroidShadow.elevation(4)) : null,
      onFocusVisible: active ? Style(outline: .new(outlineColor: theme.primary, outlineWidth: 2)) : null,
    ).merge(local);
  }
}
