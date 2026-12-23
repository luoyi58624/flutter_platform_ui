import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../commons/theme.dart' show ElThemeType;
import '../commons/token.dart' show ElTokens;
import '../cores/div/index.dart';
import '../cores/menu/style.dart' show ElMenuStyle;
import '../cores/popup/transition/index.dart' show ElPopupTransition;
import 'basic/icon/index.dart';
import 'data/menu/index.dart';
import 'feedback/context_menu/mobile.dart' show MobileContextMenuTransition;
import 'scroll/refresh/index.dart';

/// 根据菜单面板所在的上下文构建本层和子菜单共享的样式。
typedef ElMenuStyleBuilder = ElMenuStyle Function(BuildContext context);

/// 根据右键菜单触发区域的上下文构建过渡，返回 null 时立即显示和关闭。
typedef ElContextMenuTransitionBuilder = ElPopupTransition? Function(BuildContext context);

/// 为子树安装组件预设及其样式。嵌套时使用最近的组件实现，变量仍按 [ElView] 规则继承。
class ElComponentProvider extends StatelessWidget {
  const ElComponentProvider({
    super.key,
    required this.components,
    required this.child,
  });

  /// 本层安装的组件预设。
  final ElComponents components;

  /// 使用本层预设的子树。
  final Widget child;

  /// 读取最近的组件预设，未安装时使用内置预设。
  static ElComponents of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_ElComponentScope>()
          ?.components ??
      const ElComponents();

  @override
  Widget build(BuildContext context) {
    final theme = components.theme;
    final darkTheme = components.darkTheme;
    return ElView(
      style: ElStyle(
        vars: theme,
        color: theme[ElTokens.textColor] as Color?,
        iconColor: theme[ElTokens.iconColor] as Color?,
        bgColor: theme[ElTokens.bgColor] as Color?,
        onDark: darkTheme.isEmpty
            ? null
            : ElStyle(
                vars: darkTheme,
                color: darkTheme[ElTokens.textColor] as Color?,
                iconColor: darkTheme[ElTokens.iconColor] as Color?,
                bgColor: darkTheme[ElTokens.bgColor] as Color?,
              ),
      ),
      child: _ElComponentScope(components: components, child: child),
    );
  }
}

/// 弹层捕获时直接携带原作用域的配置，保留弹层打开位置的组件实现。
class _ElComponentScope extends InheritedTheme {
  const _ElComponentScope({required this.components, required super.child});

  final ElComponents components;

  @override
  bool updateShouldNotify(_ElComponentScope oldWidget) =>
      components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      _ElComponentScope(components: components, child: child);
}

/// 组件预设。默认跟随运行平台，可覆写 [isDesktop] 统一切换图标、菜单样式和过渡。
@immutable
class ElComponents {
  const ElComponents({
    this.theme = const {
      ElTokens.white: Color(0xffffffff),
      ElTokens.black: Color(0xff000000),
      ElTokens.bgColor: Color(0xffffffff),
      ElTokens.cardColor: Color(0xffeeeeee),
      ElTokens.textColor: Color(0xff242424),
      ElTokens.iconColor: Color(0xff242424),
      ElThemeType.primary: Color(0xff409eff),
      ElThemeType.secondary: Color(0xff409eff),
      ElThemeType.success: Color(0xff67c23a),
      ElThemeType.info: Color(0xff909399),
      ElThemeType.warning: Color(0xffe6a23c),
      ElThemeType.error: Color(0xfff56c6c),
    },
    this.darkTheme = const {
      ElTokens.bgColor: Color(0xff303438),
      ElTokens.cardColor: Color(0xff3a3e42),
      ElTokens.textColor: Color(0xfff1f2f3),
      ElTokens.iconColor: Color(0xfff1f2f3),
    },
  });

  /// 预设的基础变量。[ElComponentProvider] 将 `ElTokens.textColor`、`ElTokens.iconColor`、`ElTokens.bgColor` 同步为文字色、图标色和背景色。
  final Map<Object, Object> theme;

  /// 暗色模式下覆盖的变量，未声明的键沿用 [theme]。
  final Map<Object, Object> darkTheme;

  /// 是否使用桌面端外观，默认跟随运行平台。
  bool get isDesktop => switch (defaultTargetPlatform) {
    .windows || .linux || .macOS => true,
    _ => false,
  };

  /// 通用图标跟随预设，可单独覆写。
  ElPlatformIcons get icons =>
      isDesktop ? const ElDesktopPlatformIcons() : const ElMobilePlatformIcons();

  /// 供右键菜单、菜单栏和下拉菜单共用的面板样式。
  ElMenuStyleBuilder get menuStyleBuilder =>
      isDesktop ? desktopMenuStyle : mobileMenuStyle;

  /// 右键菜单的根面板过渡。桌面端默认立即显示和关闭。
  ElContextMenuTransitionBuilder get contextMenuTransitionBuilder =>
      (context) => isDesktop ? null : const MobileContextMenuTransition();

  /// 刷新跟随列表的滚动平台，不随组件外观切换。
  ElRefresherBuilder get refresherBuilder => (context) {
    final behavior =
        Scrollable.maybeOf(context)?.widget.scrollBehavior ??
        ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const ElAndroidRefresher(),
      .iOS || .windows || .linux || .macOS => const ElIosRefresher(),
    };
  };
}
