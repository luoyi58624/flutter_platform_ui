part of 'index.dart';

extension on AndroidButtonState {
  /// 普通按钮浮在低层表面；有语义色时为填充按钮，未指定颜色的 flat 使用次级容器色。
  Style _m3Surface(BuildContext context) {
    final type = widget.type;
    final variant = widget.variant;
    final loading = widget.loading;
    final style = widget.style;
    final block = widget.block;
    final vars = Div.of(context);
    final theme = vars.getStyle(Tokens.button)!;
    final height = block ? vars.getVar<double>(Tokens.buttonBlockHeight) ?? theme.minHeight : theme.minHeight;
    final raised = variant == .base && type == null;
    final filled = variant == .base || variant == .flat;
    final accent = vars.getThemeColor(type ?? .primary);
    const clear = Color(0x00000000);
    final (fill, label) = switch ((variant, type)) {
      (.base, null) => (theme.bgColor!, AndroidContrast.readableInk(accent, theme.bgColor!)),
      (.flat, null) => (vars.secondaryContainer, vars.onSecondaryContainer),
      (.flat, _) => _tonal(vars, accent),
      (.outline || .text, _) => (clear, accent),
      (.base, _) => (accent, vars.onFill(Color.alphaBlend(accent, vars.currentBgColor))),
    };
    final local = style?.resolveEnvironment(context);
    final bg = local?.bgColor ?? fill;
    final ink =
        local?.color ?? (bg == fill || bg.a == 0 ? label : vars.onFill(Color.alphaBlend(bg, vars.currentBgColor)));
    final muted = vars.textColor.withValues(alpha: .38);
    final faint = vars.textColor.withValues(alpha: .12);
    Border? edge(Color? color) =>
        variant == .outline ? .all(borderWidth: theme.border?.borderTop.borderWidth ?? 1, borderColor: color) : null;

    return Style(
      width: block ? '100%' : null,
      alignment: .center,
      widthFactor: block ? null : 1,
      heightFactor: 1,
      minWidth: style?.width == null ? 64 : null,
      minHeight: style?.height == null ? height : null,
      padding: .symmetric(horizontal: variant == .text ? 12 : 24),
      clipBehavior: .antiAlias,
      borderRadius: theme.borderRadius,
      fontSize: theme.fontSize,
      fontWeight: .w500,
      lineHeight: 20 / 14,
      letterSpacing: .1,
      iconSize: theme.iconSize,
      bgColor: bg,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      border: edge(theme.border?.borderTop.borderColor),
      userSelect: .none,
      cursor: SystemMouseCursors.click,
      boxShadow: raised ? AndroidShadow.card : null,
      onHover: filled ? .new(boxShadow: raised ? AndroidShadow.button : AndroidShadow.card) : null,
      onFocusVisible: .new(outline: .new(outlineColor: accent, outlineWidth: 2, outlineOffset: 2)),
      onDisabled: .new(
        bgColor: filled ? faint : clear,
        color: muted,
        iconColor: muted,
        vars: {Tokens.currentColor: muted},
        border: edge(faint),
        boxShadow: const [],
        cursor: loading ? SystemMouseCursors.basic : SystemMouseCursors.forbidden,
      ),
      transition: loading ? const [] : const [.all()],
    );
  }

  /// 有明确语义色的色调按钮保留该色相，和同色的实心按钮区分。
  (Color, Color) _tonal(StyleContext vars, Color accent) {
    final fill = Color.alphaBlend(accent.withValues(alpha: .16), vars.bgColor);
    return (fill, AndroidContrast.readableInk(accent, fill));
  }
}
