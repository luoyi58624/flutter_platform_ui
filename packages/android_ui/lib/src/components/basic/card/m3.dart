part of 'index.dart';

extension on AndroidCard {
  /// 抬升、填充、描边分别使用低层容器、最高层容器和页面表面。
  Style _m3Face(StyleContext theme, bool active, Style? local) => Style(
    bgColor: switch (variant) {
      .base => theme.cardColor,
      .flat => theme.surfaceContainerHighest,
      .outline => theme.bgColor,
      .text => null,
    },
    borderRadius: local?.clipPath == null ? .circular(12) : null,
    border: variant == .outline ? .all(borderColor: theme.dividerColor) : null,
    boxShadow: variant == .base ? AndroidShadow.card : null,
    onHover: active && variant != .text && local?.boxShadow == null
        ? .new(boxShadow: variant == .base ? AndroidShadow.button : AndroidShadow.card)
        : null,
  );
}
