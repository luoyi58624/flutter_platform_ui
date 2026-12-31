import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show BrowserContextMenu;
import 'package:win_example/src/ui.dart';

import 'src/apps/registry.dart';
import 'src/desktop/app.dart';
import 'src/desktop/session.dart';
import 'src/host/unavailable.dart' if (dart.library.io) 'src/host/windows.dart';

Future<void> main(List<String> arguments) async {
  // 由示例宿主选择显示自定义右键菜单，组件库不改动全局浏览器设置。
  if (kIsWeb) {
    WidgetsFlutterBinding.ensureInitialized();
    await BrowserContextMenu.disableContextMenu();
  }
  final win7 = arguments.contains('--win7');
  Components.instance = WinComponents(win7: win7);
  runApp(
    App(
      child: WindowsExample(
        win7: win7,
        useHost: !arguments.contains('--demo'),
        launchExplorer: arguments.contains('--explorer'),
        launchTasks: arguments.contains('--tasks'),
      ),
    ),
  );
}

/// 启动一个独立的桌面会话。切换预设时不重建导航器或文件系统。
class WindowsExample extends StatefulWidget {
  const WindowsExample({
    super.key,
    this.win7 = false,
    this.dark = false,
    this.useHost = false,
    this.launchExplorer = false,
    this.launchTasks = false,
  });
  final bool win7;
  final bool dark;

  /// Windows 主入口使用本机窗口。直接嵌入控件演示或传入 --demo 时保持模拟。
  final bool useHost;
  final bool launchExplorer;
  final bool launchTasks;
  @override
  State<WindowsExample> createState() => _WindowsExampleState();
}

class _WindowsExampleState extends State<WindowsExample> {
  late final session = DesktopSession(
    buildContent: Applications.build,
    win7: widget.win7,
    dark: widget.dark,
    machine: HostPlatform.current,
    useHost: widget.useHost,
  );

  @override
  void initState() {
    super.initState();
    if (widget.launchExplorer || widget.launchTasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.launchExplorer) session.launch(.explorer);
        if (widget.launchTasks) session.launch(.tasks);
      });
    }
  }

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DesktopApp(session: session);
}
