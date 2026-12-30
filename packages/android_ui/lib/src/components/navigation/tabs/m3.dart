part of 'index.dart';

extension<T> on AndroidTabs<T> {
  Style _m3Style(BuildContext context, TabItemState<T> tab) {
    final vars = Div.of(context);
    final ink = tab.selected ? vars.primary : vars.iconColor;
    return Style(
      padding: .symmetric(horizontal: 16),
      fontSize: 14,
      fontWeight: .w500,
      lineHeight: 20 / 14,
      letterSpacing: .1,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
      color: ink,
      iconColor: ink,
      border: .only(borderBottom: .new(borderWidth: 1, borderColor: vars.dividerColor)),
      onFocusVisible: .new(bgColor: ink.withValues(alpha: .10)),
      onDisabled: const .new(opacity: .38),
    );
  }

  Widget _m3Tab(BuildContext context, TabItemState<T> tab, Div row) {
    final primary = Div.of(context).primary;
    return row.withRipple(
      color: primary,
      foreground: !tab.selected || tab.item.style?.border != null || tabStyle?.border != null
          ? null
          : Div(
              style: const .new(width: '100%', height: '100%', alignment: .bottomCenter),
              child: Div(
                style: .new(
                  width: '50%',
                  minWidth: 24,
                  maxWidth: 72,
                  height: 3,
                  borderRadius: .vertical(top: .circular(3)),
                  bgColor: tab.disabled ? primary.withValues(alpha: .38) : primary,
                ),
              ),
            ),
    );
  }
}
