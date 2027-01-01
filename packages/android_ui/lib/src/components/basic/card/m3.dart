part of 'index.dart';

extension on AndroidCardState {
  /// 抬升、填充、描边分别使用低层容器、最高层容器和页面表面。
  Style _m3Face(StyleContext theme, bool active, Style? local) => Style(
    bgColor: switch (_variant) {
      .base => theme.cardColor,
      .flat => theme.surfaceContainerHighest,
      .outline => theme.bgColor,
      .text => null,
    },
    borderRadius: local?.clipPath == null ? .circular(12) : null,
    border: _variant == .outline ? .all(borderColor: theme.dividerColor) : null,
    boxShadow: _variant == .base ? AndroidShadow.card : null,
    onHover: active && _variant != .text && local?.boxShadow == null
        ? .new(boxShadow: _variant == .base ? AndroidShadow.button : AndroidShadow.card)
        : null,
  );
}
