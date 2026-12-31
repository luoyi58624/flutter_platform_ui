import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 让触发器、导航路由、弹出层都位于相同的主题、字号和方向下。
abstract final class WinStage {
  static Widget build(
    Widget child, {
    double width = 290,
    double scale = 1,
    bool dark = false,
    bool fluent = false,
    bool rtl = false,
    WinComponents components = const .new(),
    bool animations = true,
    GlobalKey? frame,
  }) {
    Components.instance = components;
    final app = WidgetsApp(
      color: const Color(0xffffffff),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      builder: (context, navigator) => Directionality(
        textDirection: rtl ? .rtl : .ltr,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: !animations),
          child: WinFluent(enabled: fluent, child: navigator!),
        ),
      ),
      home: Center(
        child: SizedBox(width: width, child: child),
      ),
    );
    return ThemeModeProvider(
      data: .new(brightness: dark ? .dark : .light),
      child: App(
        child: frame == null ? app : RepaintBoundary(key: frame, child: app),
      ),
    );
  }
}
