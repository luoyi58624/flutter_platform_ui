import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show AppBarState, Scaffold;
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/shadow.dart';
import '../../basic/more_button/index.dart' show AndroidMoreButton;

/// Material 的状态栏遮罩和两档阴影只在 Android 顶栏生效。
class const AndroidAppBarThemeData({
  super.style,
  super.centerTitle,

  /// 状态栏遮罩。全渐变背景由调用方负责对比度。
  final bool? statusBarShadow,

  /// 静止时的阴影层级。
  final double? elevation,

  /// 正文滚入顶栏下方时的层级。
  final double? scrolledUnderElevation,
}) extends AppBarThemeData {
  this
    : assert(elevation == null || elevation >= 0 && elevation < double.infinity),
      assert(scrolledUnderElevation == null || scrolledUnderElevation >= 0 && scrolledUnderElevation < double.infinity);

  @override
  AndroidAppBarThemeData merge(AppBarThemeData? other) {
    if (other == null) return this;
    final material = other is AndroidAppBarThemeData ? other : null;
    return .new(
      style: style?.merge(other.style) ?? other.style,
      centerTitle: other.centerTitle ?? centerTitle,
      statusBarShadow: material?.statusBarShadow ?? statusBarShadow,
      elevation: material?.elevation ?? elevation,
      scrolledUnderElevation: material?.scrolledUnderElevation ?? scrolledUnderElevation,
    );
  }
}

/// M2 使用投影，M3 在正文滚入后抬高表面色阶。
class AndroidAppBarState extends AppBarState {
  @override
  AndroidAppBarThemeData get themeData => context.appBarTheme(super.themeData);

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
  Widget buildToolbar(covariant AndroidAppBarThemeData theme, Style? style) {
    final vars = Div.of(context);
    final overrides = style?.resolveEnvironment(context);
    final elevation = theme.elevation!;
    final scrolled = theme.scrolledUnderElevation;
    final m3 = context.useM3;
    final fill =
        overrides?.bgColor ??
        (m3
            ? vars.bgColor
            : vars.isDark
            ? vars.cardColor
            : vars.primary);
    final surface = fill.a == 1 ? fill : Color.alphaBlend(fill, _backdrop(context, vars));
    final ink =
        overrides?.color ??
        (m3
            ? AndroidContrast.readableInk(vars.textColor, surface)
            : AndroidContrast.prefersBlack(surface.computeLuminance())
            ? black
            : white);
    final base = Style(
      iconSize: 24,
      boxShadow: m3
          ? AndroidShadow.elevation(elevation)
          : elevation == 0
          ? null
          : AndroidShadow.scale(AndroidShadow.appBar, elevation / 4),
    );
    final under = scrolled == null || overrides?.boxShadow != null
        ? null
        : m3
        ? _m3Under(vars, scrolled, overrides)
        : Style(boxShadow: AndroidShadow.scale(AndroidShadow.appBar, scrolled / 4));
    // 按原透明度绘制，子组件按合成后的表面色计算对比度。
    final bar = base
        .copyWith(bgColor: fill, color: ink, vars: {Tokens.currentColor: ink, Tokens.currentBgColor: surface})
        .merge(overrides);
    return buildBar(
      statusBarScrim: theme.statusBarShadow! && bar.gradient == null ? const .new(0x33000000) : null,
      style: bar,
      scrolledUnderStyle: under,
      toolbarStyle: .new(
        clipBehavior: .hardEdge,
        padding: bar.padding == null ? const .symmetric(horizontal: 4) : null,
        vars: bar.iconColor == null ? null : {Tokens.currentColor: bar.iconColor!},
      ),
      backButtonBuilder: _backButton,
      // 末尾只拉高默认图标热区，不拉长调用者给定尺寸的操作。
      actionSlot: (action) =>
          action is IconButton && action.style?.height == null || action is AndroidMoreButton && action.child == null
          ? SizedBox(height: double.infinity, child: action)
          : action,
      centerTitle: theme.centerTitle!,
      middleSpacing: 12,
    );
  }

  /// 仅半透明顶栏订阅页面。独立嵌入其他容器时，沿用最近容器的合成底色。
  static Color _backdrop(BuildContext context, StyleContext vars) {
    final scope = Scaffold.maybeOf(context);
    final page = scope?.inAppBar == true ? scope!.style.resolveEnvironment(context).bgColor : null;
    return page == null ? vars.currentBgColor : Color.alphaBlend(page, vars.currentBgColor);
  }

  Style? _m3Under(StyleContext vars, double elevation, Style? custom) {
    if (elevation == 0 || custom?.bgColor != null || custom?.gradient != null) return null;
    final bg = vars.surfaceContainer;
    return .new(bgColor: bg, vars: {Tokens.currentBgColor: bg});
  }
}
