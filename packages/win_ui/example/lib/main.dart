import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show BrowserContextMenu;
import 'package:win_example/src/ui.dart';

import 'src/apps/registry.dart';
import 'src/desktop/app.dart';
import 'src/desktop/session.dart';

Future<void> main() async {
  // 由示例宿主选择显示自定义右键菜单，组件库不改动全局浏览器设置。
  if (kIsWeb) {
    WidgetsFlutterBinding.ensureInitialized();
    await BrowserContextMenu.disableContextMenu();
  }
  runApp(const WindowsExample());
}

/// 启动一个独立的桌面会话。切换预设时不重建导航器或文件系统。
class WindowsExample extends StatefulWidget {
  const WindowsExample({super.key, this.win7 = false, this.dark = false});
  final bool win7;
  final bool dark;
  @override
  State<WindowsExample> createState() => _WindowsExampleState();
}

class _WindowsExampleState extends State<WindowsExample> {
  late final session = DesktopSession(buildContent: Applications.build, win7: widget.win7, dark: widget.dark);

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DesktopApp(session: session);
}
