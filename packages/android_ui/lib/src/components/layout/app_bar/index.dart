import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show AppBar, Scaffold;
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 顶栏。导航、状态栏和正文滚动由 [AppBar] 处理。
class const AndroidAppBar({
  super.key,

  /// 起始侧的操作，例如打开抽屉的按钮。指定后优先于自动返回按钮。
  final Widget? leading,

  /// 当页面可返回且未提供 [leading] 时显示返回或关闭按钮。
  final bool automaticallyImplyLeading = true,

  /// 标题，可以是字符串或自定义组件。
  final Object? title,

  /// 末尾操作，按阅读顺序排列。
  final List<Widget> actions = const [],

  /// 不预留状态栏空间，也不修改系统图标明暗。
  final bool ignoreStatusBar = false,

  /// 仅覆盖当前顶栏的外观，未指定的字段继承祖先的 [AppBarThemeData]。
  final AppBarThemeData? themeData,
}) extends StatelessWidget implements PreferredSizeWidget {
  @override
  Size get preferredSize => Size.fromHeight(Style.resolveLength(themeData?.style?.height, double.infinity) ?? 56);

  /// 顶栏使用品牌按钮，路由判断和退出仍由基础顶栏负责。
  static Widget _backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
    final icons = Components.instance.icons;
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    return IconButton(
      icon: close ? icons.close : icons.back,
      tooltip: close ? labels?.closeButtonTooltip : labels?.backButtonTooltip,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final theme = vars.getVar<AppBarThemeData>(Tokens.appBar)!.merge(themeData);
    final overrides = theme.style?.resolveEnvironment(context);
    final elevation = theme.elevation!;
    final scrolled = theme.scrolledUnderElevation;
    final m3 = context.useM3;
    final fill = overrides?.bgColor ?? (m3 ? vars.bgColor : _m2Fill(vars));
    final surface = fill.a == 1 ? fill : Color.alphaBlend(fill, _backdrop(context, vars));
    final ink =
        overrides?.color ??
        (m3
            ? AndroidContrast.readableInk(vars.textColor, surface)
            : AndroidContrast.prefersBlack(surface.computeLuminance())
            ? black
            : white);
    final base = m3 ? _m3Bar(elevation) : _m2Bar(elevation);
    final under = scrolled == null || overrides?.boxShadow != null
        ? null
        : m3
        ? _m3Under(vars, scrolled, overrides)
        : Style(boxShadow: AndroidShadow.scale(AndroidShadow.appBar, scrolled / 4));
    // 背景仍按原透明度绘制。将最终表面色与各自的前景色传给标题和操作，避免取到页面配色。
    final icons = context.iconButtonTheme(vars.getVar<IconButtonThemeData>(Tokens.iconButton)!);
    final actionsStyle = Style(
      height: '100%',
      vars: {Tokens.currentColor: overrides?.iconColor ?? ink, Tokens.currentBgColor: surface},
    ).merge(icons.style);
    final style = base.copyWith(bgColor: fill, color: ink).merge(overrides);
    final actionsTheme = icons
        .copyWith(style: actionsStyle)
        .merge(style.vars?[Tokens.iconButton] as IconButtonThemeData?);
    return AppBar(
      ignoreStatusBar: ignoreStatusBar,
      statusBarScrim: theme.statusBarShadow! && style.gradient == null ? const Color(0x33000000) : null,
      style: style.copyWith(
        vars: {
          Tokens.currentColor: ink,
          Tokens.currentBgColor: surface,
          ...?style.vars,
          Tokens.iconButton: actionsTheme,
        },
      ),
      scrolledUnderStyle: under,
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
