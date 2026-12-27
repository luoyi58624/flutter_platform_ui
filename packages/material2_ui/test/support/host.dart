import 'package:material2_ui/src/core.dart';
import 'package:material2_ui/material2_ui.dart';

/// 无设备、无网络的组件测试宿主，统一安装 M2 配色和导航环境。
abstract final class M2TestHost {
  static Widget build(Widget child, {Brightness brightness = .light, TextDirection direction = .ltr}) => WidgetsApp(
    debugShowCheckedModeBanner: false,
    color: Color(0xffffffff),
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: Directionality(
      textDirection: direction,
      child: ThemeModeProvider(
        data: ThemeModeData(brightness: brightness),
        child: ComponentProvider(
          components: M2Components(),
          child: Center(child: child),
        ),
      ),
    ),
  );
}
