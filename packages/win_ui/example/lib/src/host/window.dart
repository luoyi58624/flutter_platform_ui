import 'package:win_example/src/ui.dart';

import '../desktop/session.dart';
import 'control.dart';
import 'machine.dart';

/// 本机视图同时遵守窗口、虚拟桌面、锁屏和宿主应用的可见性。
/// 非活动但仍可见的窗口允许继续更新，如两个窗口并排对照时。
abstract class HostWindowState<T extends StatefulWidget> extends State<T> with WidgetsBindingObserver {
  late DesktopSession session;
  late WinWindow window;
  bool _sessionBound = false;
  bool _ticker = false;
  bool _shown = false;
  bool busy = false;

  MachineSource get source;
  MachineControl? get control => switch (source) {
    final MachineControl value => value,
    _ => null,
  };

  /// 窗口消失或切回模拟模式后，迟到的确认不能触发下一个真实操作。
  bool get interactive => mounted && !window.closed && window.active && _shown && session.useHost;

  /// 每个窗口一次只处理一个显式请求，防止双击、连键或旧菜单重放命令。
  Future<void> command(String title, Future<void> Function(MachineControl api) run) async {
    final api = control;
    if (busy || api == null || !interactive) return;
    setState(() => busy = true);
    try {
      await run(api);
    } on MachineProblem catch (problem) {
      if (mounted && !window.closed && session.useHost) {
        if (interactive) {
          await WinMessageBox.show(context, title: title, message: problem.message);
        } else {
          session.notice(title, problem.message);
        }
      }
    } finally {
      if (mounted && !window.closed) setState(() => busy = false);
    }
  }

  bool get dark => session.prefs.dark;
  Color get paper => Color(dark ? 0xff292929 : 0xffffffff);
  Color get ink => session.prefs.foreground;
  Color get muted => Color(dark ? 0xffbababa : 0xff616161);
  Color get edge => Color(dark ? 0xff555555 : 0xffd9d9d9);
  Color get link => Color(dark ? 0xff74c5ff : 0xff0066b4);

  /// 隐藏时释放订阅和定时器，不销毁当前的布局、选区和导航状态。
  void visibilityChanged(bool shown);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = DesktopSession.of(context);
    if (!_sessionBound || owner != session) {
      if (_sessionBound) session.screen.removeListener(_update);
      session = owner;
      session.screen.addListener(_update);
      _sessionBound = true;
    }
    window = WinWindow.of(context);
    _ticker = TickerMode.valuesOf(context).enabled;
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _update();

  void _update() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final foreground = lifecycle == null || lifecycle == .resumed || lifecycle == .inactive;
    final shown = foreground && _ticker && window.visible && session.screen.value == .desktop;
    if (shown == _shown) return;
    _shown = shown;
    visibilityChanged(shown);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    session.screen.removeListener(_update);
    super.dispose();
  }
}

/// 本机视图按系统计数器单位显示。缺失值和真正的零分开处理。
abstract final class HostFormat {
  static String bytes(num? value) {
    if (value == null) return '—';
    const units = ['字节', 'KB', 'MB', 'GB', 'TB', 'PB'];
    var scaled = value.toDouble();
    var index = 0;
    while (scaled >= 1024 && index < units.length - 1) {
      index++;
      scaled /= 1024;
    }
    final precision = index == 0 || scaled >= 100 ? 0 : 1;
    return '${scaled.toStringAsFixed(precision)} ${units[index]}';
  }

  static String percent(double? value) => value == null ? '—' : '${value.round()}%';

  static String rate(double? value) => value == null ? '—' : '${bytes(value)}/秒';

  /// Win32 FILETIME 以 1601 年为纪元，单位是 100 纳秒。
  static String started(int ticks) => modified(ticks ~/ 10000 - 11644473600000);

  static String modified(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.year}/${date.month}/${date.day}  ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
