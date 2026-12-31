import 'package:android_ui/src/core.dart';
import 'package:android_ui/android_ui.dart';

/// 测试自定义图标时仍安装完整的 M2 预设，保留按钮等组件的主题变量。
class TestIconPreset extends AndroidComponents {
  const TestIconPreset(this.icons);

  @override
  final PlatformIcons icons;
}

/// 无设备、无网络的组件测试宿主，统一安装 M2 配色和导航环境。
abstract final class AndroidTestHost {
  static Widget build(
    Widget child, {
    AndroidComponents components = const .new(),
    Brightness brightness = .light,
    TextDirection direction = .ltr,
    Style? style,
    GlobalKey? frame,
  }) {
    Components.instance = components;
    final app = WidgetsApp(
      debugShowCheckedModeBanner: false,
      color: const .new(0xffffffff),
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      // 和应用入口一致，页面和 Overlay 从 Navigator 的公共祖先读取主题。
      builder: (_, navigator) => Directionality(textDirection: direction, child: navigator!),
      home: Center(child: child),
    );
    return ThemeModeProvider(
      data: .new(brightness: brightness),
      child: App(
        style: style,
        child: frame == null ? app : RepaintBoundary(key: frame, child: app),
      ),
    );
  }
}
