import 'package:core_widgets/flutter_widgets.dart';

import '../presentation/page_route/index.dart';
import 'index.dart' show CupertinoVersion;
import 'theme.dart';

/// 安装 iOS 预设、路由、明暗模式与滚动行为的应用入口。也可在现有 WidgetsApp 中单独使用 CupertinoTheme。
class CupertinoApp extends StatelessWidget {
  /// 首页、命名路由和路由工厂沿用 WidgetsApp 的查找顺序。
  const CupertinoApp({
    super.key,
    this.home,
    this.version = .ios18,
    this.theme = const .new(),
    this.navigatorKey,
    this.routes = const {},
    this.initialRoute,
    this.onGenerateRoute,
    this.onUnknownRoute,
    this.navigatorObservers = const [],
    this.builder,
    this.title = '',
    this.locale,
    this.localizationsDelegates,
    this.supportedLocales = const [Locale('en', 'US')],
    this.restorationScopeId,
    this.scrollBehavior = const CupertinoScrollBehavior(),
    this.debugShowCheckedModeBanner = false,
  }) : routerConfig = null;

  /// 由应用提供声明式路由与深链解析，组件预设和滚动行为与普通入口一致。
  const CupertinoApp.router({
    super.key,
    required RouterConfig<Object> this.routerConfig,
    this.version = .ios18,
    this.theme = const .new(),
    this.builder,
    this.title = '',
    this.locale,
    this.localizationsDelegates,
    this.supportedLocales = const [Locale('en', 'US')],
    this.restorationScopeId,
    this.scrollBehavior = const CupertinoScrollBehavior(),
    this.debugShowCheckedModeBanner = false,
  }) : home = null,
       navigatorKey = null,
       routes = const {},
       initialRoute = null,
       onGenerateRoute = null,
       onUnknownRoute = null,
       navigatorObservers = const [];

  /// 声明式路由配置，仅由 [CupertinoApp.router] 使用。
  final RouterConfig<Object>? routerConfig;

  /// 根页面。
  final Widget? home;

  /// 全局组件版本和外观。
  final CupertinoVersion version;
  final CupertinoThemeData theme;

  /// 根导航器与命名路由表。
  final GlobalKey<NavigatorState>? navigatorKey;
  final Map<String, WidgetBuilder> routes;

  /// 初始路由名称。
  final String? initialRoute;

  /// 命名路由表未命中时的工厂和兜底工厂。
  final RouteFactory? onGenerateRoute, onUnknownRoute;

  /// 观察根导航器的路由变更。
  final List<NavigatorObserver> navigatorObservers;

  /// 位于主题之下、导航器之上。没有提供路由时 child 为 null。
  final TransitionBuilder? builder;

  /// 应用切换器中的名称。
  final String title;

  /// 语言与本地化代理。未指定 locale 时与平台协商。
  final Locale? locale;
  final Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates;
  final Iterable<Locale> supportedLocales;

  /// 根状态恢复作用域。
  final String? restorationScopeId;

  /// 默认为 iOS 惯性和回弹。
  final ScrollBehavior scrollBehavior;

  /// 是否显示调试角标。
  final bool debugShowCheckedModeBanner;

  @override
  Widget build(BuildContext context) {
    if (routerConfig != null) {
      return WidgetsApp.router(
        routerConfig: routerConfig,
        color: theme.primaryColor ?? const .new(0xff007aff),
        title: title,
        locale: locale,
        localizationsDelegates: localizationsDelegates,
        supportedLocales: supportedLocales,
        restorationScopeId: restorationScopeId,
        debugShowCheckedModeBanner: debugShowCheckedModeBanner,
        builder: _wrap,
      );
    }
    if (home == null && builder == null && routes.isEmpty && onGenerateRoute == null && onUnknownRoute == null) {
      throw FlutterError('CupertinoApp 需要首页、路由或 builder。');
    }
    return WidgetsApp(
      color: theme.primaryColor ?? const .new(0xff007aff),
      home: home,
      navigatorKey: navigatorKey,
      routes: routes,
      initialRoute: initialRoute,
      onGenerateRoute: onGenerateRoute,
      onUnknownRoute: onUnknownRoute,
      navigatorObservers: navigatorObservers,
      pageRouteBuilder: <T>(settings, builder) => CupertinoPageRoute<T>(settings: settings, builder: builder),
      title: title,
      locale: locale,
      localizationsDelegates: localizationsDelegates,
      supportedLocales: supportedLocales,
      restorationScopeId: restorationScopeId,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      builder: _wrap,
    );
  }

  Widget _wrap(BuildContext context, Widget? child) => CupertinoTheme(
    data: theme,
    version: version,
    child: ScrollConfiguration(
      behavior: scrollBehavior,
      child: Builder(builder: (context) => builder == null ? child! : builder!(context, child)),
    ),
  );
}

/// 无论宿主平台如何，使用 iOS 的滚动惯性；拖动设备和键盘修饰键沿用 Flutter 默认值。
class CupertinoScrollBehavior extends ScrollBehavior {
  /// 适用于 Flutter Scrollable 与 core_widgets 的 Scroll。
  const CupertinoScrollBehavior();

  @override
  TargetPlatform getPlatform(BuildContext context) => .iOS;
}
