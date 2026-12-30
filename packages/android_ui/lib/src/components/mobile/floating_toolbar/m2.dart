part of 'index.dart';

extension on AndroidFloatingToolbar {
  Widget _buildM2(BuildContext context) {
    final vars = Div.of(context);
    final dark = vars.isDark;
    final ink = dark ? Color(0xffe8eaed) : Color(0xff222222);
    final local = vars.getStyle(Tokens.floatingToolbar, style);
    final surface = Style(
      bgColor: .new(0xeafdfdfd),
      onDark: .new(bgColor: .new(0xe82c2c2c)),
      borderRadius: .circular(10),
      clipBehavior: .antiAlias,
      backdropFilter: Filter(blur: 13),
      boxShadow: AndroidShadow.menu,
      fontSize: 14,
      fontWeight: .w600,
      color: ink,
      iconColor: ink,
    ).merge(local).resolveEnvironment(context);
    final action =
        Style(
              fontSize: surface.fontSize,
              fontWeight: surface.fontWeight,
              color: surface.color,
              iconColor: surface.iconColor,
              onDisabled: .new(opacity: .36),
            )
            .merge(
              AndroidRippleExt.feedback(
                dark ? vars.white : vars.black,
                hoverOpacity: dark ? 20 / 255 : 15 / 255,
                pressOpacity: dark ? 36 / 255 : 26 / 255,
              ),
            )
            .merge(actionStyle)
            .resolveEnvironment(context);
    final bg = Color.alphaBlend(surface.bgColor!, vars.currentBgColor);
    final panel = surface.copyWith(
      vars: {...?surface.vars, Tokens.currentColor: action.color ?? ink, Tokens.currentBgColor: bg},
    );
    return FloatingToolbar(
      items: items,
      isAbove: isAbove,
      style: panel,
      actionStyle: action,
      interaction: !kIsWeb && defaultTargetPlatform == .android ? .touch : .anchored,
      overflowStyle: PlatformMenuStyle.mobile.copyWith(
        style: panel.merge(Style(minWidth: 156, maxWidth: 210, padding: .symmetric(vertical: 4))),
        itemStyle: Style(
          minHeight: 42,
          padding: .symmetric(horizontal: 12),
          alignment: AlignmentDirectional.centerStart,
          fontSize: action.fontSize,
          fontWeight: action.fontWeight,
          color: action.color,
          iconColor: action.iconColor,
          onHover: action.onHover,
          onTap: action.onTap,
          onDisabled: Style(opacity: .36).merge(action.onDisabled),
        ),
      ),
    );
  }
}
