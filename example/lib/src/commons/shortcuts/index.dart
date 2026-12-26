import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import 'history.dart';

/// 每个示例应用持有一份快捷键配置，不依赖菜单是否挂载。
class AppShortcuts {
  /// Windows、Linux 使用 Ctrl+P，macOS 使用 ⌘P。菜单和按钮也用它生成提示。
  static const openTestKey = Shortcut(LogicalKeyboardKey.keyP, primary: true);

  /// 在所有平台上使用 Ctrl+Alt+← 后退。
  static const backKey = Shortcut(LogicalKeyboardKey.arrowLeft, control: true, alt: true);

  /// 在所有平台上使用 Ctrl+Alt+→ 前进。
  static const forwardKey = Shortcut(LogicalKeyboardKey.arrowRight, control: true, alt: true);

  /// 测试页的命名路由。
  static const testRoute = '/shortcut-test';

  /// 注册到 WidgetsApp.navigatorObservers，菜单和快捷键共享同一个导航历史。
  final history = RouteHistory();

  /// 包住 Navigator，当前控件和菜单未处理的快捷键才会到达这里。
  Widget wrap(BuildContext context, Widget? child) => CallbackShortcuts(
    bindings: {openTestKey: openTestPage, backKey: history.goBack, forwardKey: history.goForward},
    child: child!,
  );

  /// 首页按钮、菜单项和全局按键共用的命令。
  void openTestPage() => history.open(testRoute);
}
