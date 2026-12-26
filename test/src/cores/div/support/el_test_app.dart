import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;

import '../../../../support/layout.dart';

/// 使用 Flutter Widgets 层搭建测试宿主。
///
/// [WidgetsApp] 负责在同一路由上更新 [home]，并提供默认键盘导航。

class ElTestApp extends StatelessWidget {
  /// 创建测试宿主。
  const ElTestApp({
    super.key,
    this.home = const TestBox(width: 0, height: 0),
    this.builder,
    this.navigatorKey,
    this.scrollBehavior,
  });

  /// 根路由页面。
  final Widget home;

  /// 根导航器的键，供测试外部操作导航栈。
  final GlobalKey<NavigatorState>? navigatorKey;

  /// 滚动行为，包住整个宿主，相当于官方 `MaterialApp.scrollBehavior`。
  final ScrollBehavior? scrollBehavior;

  /// 包在 [Navigator] 外的构造器，签名与官方 `MaterialApp.builder` 一致。
  final TransitionBuilder? builder;

  @override
  Widget build(BuildContext context) {
    final app = WidgetsApp(
      color: const Color(0xff000000),
      textStyle: const flutter.TextStyle(fontSize: 14, color: Color(0xdd000000)),
      debugShowCheckedModeBanner: false,
      home: home,
      builder: builder,
      navigatorKey: navigatorKey,
      pageRouteBuilder: <T>(settings, buildPage) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => buildPage(context)),
    );
    final behavior = scrollBehavior;
    return behavior == null ? app : ScrollConfiguration(behavior: behavior, child: app);
  }
}

/// 独立类型让按类型查找的测试只统计正文中的视图。
class ElTestScaffold extends Div {
  const ElTestScaffold({super.key, required Widget body})
    : super(
        style: const Style(bgColor: Color(0xffffffff)),
        child: body,
      );
}
