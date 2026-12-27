import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show AppBar, Scaffold;
import 'package:el_annotation/el_annotation.dart' show $absent, ElFieldGenerator, ElMergeModel, ElModelGenerator;
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

import '../../commons/contrast.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';
import '../basic/icon.dart';
import '../basic/icon_button.dart';

part 'app_bar.g.dart';

/// Material 2 顶栏。导航、状态栏和正文滚动由 [AppBar] 处理。
class const M2AppBar({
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

  /// 仅覆盖当前顶栏的外观，未指定的字段继承祖先的 [M2AppBarThemeData]。
  final M2AppBarThemeData? themeData,
}) extends StatelessWidget implements PreferredSizeWidget {
  @override
  Size get preferredSize => Size.fromHeight(Style.resolveLength(themeData?.style?.height, double.infinity) ?? 56);

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildBar);

  /// 仅在 M2 顶栏中使用品牌按钮，路由判断和退出仍由基础顶栏负责。
  static Widget _backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
    final icons = M2PlatformIcons.resolve(context);
    if (icons == null) return const SizedBox.shrink();
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    return M2IconButton(
      icon: close ? icons.close : icons.back,
      tooltip: close ? labels?.closeButtonTooltip : labels?.backButtonTooltip,
      onTap: onTap,
    );
  }

  Widget _buildBar(BuildContext context) {
    final vars = Div.of(context);
    final theme = M2AppBarThemeData.of(context).merge(themeData);
    final overrides = theme.style?.resolveEnvironment(context);
    final elevation = theme.elevation!;
    final scrolled = theme.scrolledUnderElevation;
    final fill = overrides?.bgColor ?? (vars.isDark ? vars.cardColor : vars.primary);
    final surface = fill.a == 1 ? fill : Color.alphaBlend(fill, _backdrop(context, vars));
    final ink = overrides?.color ?? (M2Contrast.prefersBlack(surface.computeLuminance()) ? vars.black : vars.white);
    // 背景仍按原透明度绘制。将最终表面色与各自的前景色传给标题和操作，避免取到页面配色。
    final actionsStyle = Style(
      height: '100%',
      vars: {Tokens.currentColor: overrides?.iconColor ?? ink, Tokens.currentBgColor: surface},
    ).merge(vars.getVar<Style>(M2IconButton));
    final style = Style(
      height: 56,
      vars: {M2IconButton: actionsStyle, Tokens.currentColor: ink, Tokens.currentBgColor: surface},
      bgColor: fill,
      color: ink,
      iconSize: 24,
      fontSize: 20,
      fontWeight: .w500,
      boxShadow: elevation == 0 ? null : M2Shadow.scale(M2Shadow.appBar, elevation / 4),
    ).merge(overrides);
    return AppBar(
      ignoreStatusBar: ignoreStatusBar,
      statusBarScrim: theme.statusBarShadow! && style.gradient == null ? const Color(0x33000000) : null,
      style: style,
      scrolledUnderStyle: scrolled == null || overrides?.boxShadow != null
          ? null
          : Style(boxShadow: M2Shadow.scale(M2Shadow.appBar, scrolled / 4)),
      child: Div(
        style: Style(
          clipBehavior: .hardEdge,
          padding: style.padding == null ? const EdgeInsets.symmetric(horizontal: 4) : null,
        ),
        child: AppBar.buildToolbar(
          context,
          leading: leading,
          automaticallyImplyLeading: automaticallyImplyLeading,
          backButtonBuilder: _backButton,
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
    final page = scope?.inAppBar == true ? scope!.state.widget.style?.resolveEnvironment(context).bgColor : null;
    return page == null ? vars.currentBgColor : Color.alphaBlend(page, vars.currentBgColor);
  }
}

/// 以 [M2AppBarThemeData] 为键放入 `Style.vars`，也可用 [M2AppBar.themeData] 局部覆盖。
@ElModelGenerator.copy()
@immutable
class M2AppBarThemeData with _$M2AppBarThemeData {
  const M2AppBarThemeData({
    this.style,
    this.centerTitle,
    this.statusBarShadow,
    this.elevation,
    this.scrolledUnderElevation,
  }) : assert(elevation == null || elevation >= 0 && elevation < double.infinity),
       assert(
         scrolledUnderElevation == null || scrolledUnderElevation >= 0 && scrolledUnderElevation < double.infinity,
       );

  /// 默认标题靠起始侧，状态栏加深，顶栏下方使用 4 级投影。
  static const theme = M2AppBarThemeData(centerTitle: false, statusBarShadow: true, elevation: 4);

  /// 读取并订阅所在区域的顶栏主题。
  static M2AppBarThemeData of(BuildContext context) =>
      theme.merge(Div.maybeOf(context)?.getVar<M2AppBarThemeData>(M2AppBarThemeData));

  /// 工具栏样式，默认高 56，不含状态栏。显式阴影优先于投影层级。
  @ElFieldGenerator(useMerge: true)
  final Style? style;

  /// 标题是否居中。
  final bool? centerTitle;

  /// 是否在纯色顶栏的状态栏区域叠加 20% 黑色。
  final bool? statusBarShadow;

  /// 常规投影层级，0 表示无投影。
  final double? elevation;

  /// 正文滚离顶部后的投影层级。未配置时不监听滚动。
  final double? scrolledUnderElevation;
}
