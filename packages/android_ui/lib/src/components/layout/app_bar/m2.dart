part of 'index.dart';

extension on AndroidAppBar {
  Widget _buildM2(BuildContext context) {
    final vars = Div.of(context);
    final theme = vars.getVar<AppBarThemeData>(Tokens.appBar)!.merge(themeData);
    final overrides = theme.style?.resolveEnvironment(context);
    final elevation = theme.elevation!;
    final scrolled = theme.scrolledUnderElevation;
    final fill = overrides?.bgColor ?? (vars.isDark ? vars.cardColor : vars.primary);
    final surface = fill.a == 1 ? fill : Color.alphaBlend(fill, _backdrop(context, vars));
    final ink =
        overrides?.color ?? (AndroidContrast.prefersBlack(surface.computeLuminance()) ? vars.black : vars.white);
    // 背景仍按原透明度绘制。将最终表面色与各自的前景色传给标题和操作，避免取到页面配色。
    final actionsStyle = Style(
      height: '100%',
      vars: {Tokens.currentColor: overrides?.iconColor ?? ink, Tokens.currentBgColor: surface},
    ).merge(vars.getStyle(Tokens.iconButton));
    final style = Style(
      height: 56,
      vars: {Tokens.iconButton: actionsStyle, Tokens.currentColor: ink, Tokens.currentBgColor: surface},
      bgColor: fill,
      color: ink,
      iconSize: 24,
      fontSize: 20,
      fontWeight: .w500,
      boxShadow: elevation == 0 ? null : AndroidShadow.scale(AndroidShadow.appBar, elevation / 4),
    ).merge(overrides);
    return AppBar(
      ignoreStatusBar: ignoreStatusBar,
      statusBarScrim: theme.statusBarShadow! && style.gradient == null ? const Color(0x33000000) : null,
      style: style,
      scrolledUnderStyle: scrolled == null || overrides?.boxShadow != null
          ? null
          : Style(boxShadow: AndroidShadow.scale(AndroidShadow.appBar, scrolled / 4)),
      child: Div(
        style: .new(
          clipBehavior: .hardEdge,
          padding: style.padding == null ? const EdgeInsets.symmetric(horizontal: 4) : null,
        ),
        child: AppBar.buildToolbar(
          context,
          leading: leading,
          automaticallyImplyLeading: automaticallyImplyLeading,
          backButtonBuilder: AndroidAppBar._backButton,
          title: title,
          actions: actions,
          centerTitle: theme.centerTitle!,
          middleSpacing: 12,
        ),
      ),
    );
  }

  /// 仅半透明顶栏订阅页面。独立嵌入其他容器时，沿用最近容器的合成底色。
  static Color _backdrop(BuildContext context, StyleContext vars) {
    final scope = Scaffold.maybeOf(context);
    final page = scope?.inAppBar == true ? scope!.style.resolveEnvironment(context).bgColor : null;
    return page == null ? vars.currentBgColor : Color.alphaBlend(page, vars.currentBgColor);
  }
}
