part of 'index.dart';

extension on AndroidCard {
  Style _m2Face(StyleContext theme, bool active, Style? local) {
    final raised = variant == .base;
    return Style(
      bgColor: variant == .text ? null : theme.cardColor,
      borderRadius: local?.clipPath == null ? .circular(8) : null,
      border: variant == .outline ? .all(borderColor: (local?.color ?? theme.textColor).withValues(alpha: .12)) : null,
      boxShadow: raised ? AndroidShadow.card : null,
      onHover: active && raised && local?.boxShadow == null ? .new(boxShadow: AndroidShadow.elevation(4)) : null,
    );
  }
}
