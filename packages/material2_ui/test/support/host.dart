import 'package:material2_ui/src/core.dart';
import 'package:material2_ui/material2_ui.dart';

/// 无设备、无网络的组件测试宿主，统一安装 M2 配色和导航环境。
abstract final class M2TestHost {
  static Widget build(Widget child, {Brightness brightness = .light, TextDirection direction = .ltr, Style? style}) =>
      WidgetsApp(
        debugShowCheckedModeBanner: false,
        color: Color(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        // 和应用入口一致，页面和 Overlay 从 Navigator 的公共祖先读取主题。
        builder: (_, navigator) => Directionality(
          textDirection: direction,
          child: ThemeModeProvider(
            data: .new(brightness: brightness),
            child: ComponentProvider(components: M2Components(), style: style, child: navigator!),
          ),
        ),
        home: Center(child: child),
      );
}
