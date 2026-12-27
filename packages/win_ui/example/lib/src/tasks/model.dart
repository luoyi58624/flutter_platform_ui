import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:win_ui/win_ui.dart';

import '../desktop/catalog.dart';
import '../desktop/device.dart';
import '../desktop/session.dart';
import 'catalog.dart';
import 'system.dart';

/// 监视器和任务管理器共用虚拟磁盘归属。优先采用当前窗口的文档，后台同步写入数据盘。
extension ProcessIO on ProcessInfo {
  String get diskPath {
    final instance = window?.id as AppInstance?;
    return instance?.file?.path ??
        (executable == 'OneDrive.exe' ? r'D:\备份\OneDrive\同步记录' : 'C:\\Windows\\Prefetch\\$executable.pf');
  }
}

/// 同一时间点的用量快照。内存以 MB 计，网络以 Mbps 计；磁盘活动时间（%）和吞吐量（MB/s）不可混用。
class const Sample({
  required final double cpu,
  required final List<double> processors,
  required final double memory,
  required final double systemDisk,
  required final double dataDisk,
  required final double sent,
  required final double received,
  required final double gpu,
  required final double serviceCpu,
  required final double diskMBps,
  required final double dataMBps,
  required final double frequency,
}) {
  static const readFraction = .79;
  static const sendFraction = .12;
  double transfer(Resource resource) {
    assert(resource.drive);
    return resource == .dataDisk ? dataMBps : diskMBps - dataMBps;
  }

  double read(Resource resource) => switch (resource) {
    .cpu => cpu,
    .memory => memory,
    .systemDisk => systemDisk,
    .dataDisk => dataDisk,
    .network => received,
    .gpu => gpu,
  };
}

/// 一行可以表示整个应用或具体的窗口/后台任务。组头不计入资源总数。
class TaskRow {
  TaskRow.single(ProcessInfo info, {this.child = false})
    : id = info.pid,
      members = [info],
      usage = info.usage,
      name = child ? info.title : info.name;
  TaskRow.app(DeskApp app, List<ProcessInfo> items)
    : id = app,
      members = items,
      usage = items.fold(const Usage(), (total, item) => total + item.usage),
      name = items.length == 1 ? app.title : '${app.title} (${items.length})',
      child = false;
  final Object id;
  final List<ProcessInfo> members;
  final Usage usage;
  final String name;
  final bool child;
  ProcessInfo get first => members.first;
  TaskGroup get group => first.group;
  bool get application => id is DeskApp;
  bool get locked => members.any((p) => p.locked);
  bool get suspended => members.every((p) => p.suspended);
  WinWindow? get window => first.window;
}

/// 一个任务管理器窗口的一致快照。采样时钟属于客户端；最小化时可停表，窗口创建/退出仍实时更新。
///
/// 不读取宿主进程。应用条目来自当前桌面的窗口集合，后台任务、性能计数器和硬件容量均为仿真值。
class TaskMonitor extends ChangeNotifier {
  TaskMonitor(this.session) {
    _tick = math.max(0, upTime.inSeconds);
    _windows = _signature();
    _rebuild();
    for (var i = _tick - 60; i <= _tick; i++) {
      _history.add(_measure(i));
    }
    session.windows.addListener(_windowsChanged);
    system.addListener(refresh);
    session.prefs.addListener(refresh);
    session.device.wlan.addListener(refresh);
  }
  final DesktopSession session;
  static const double installed = 16384;
  static const double usable = 16192;
  static const int cores = ProcessPolicy.cores;
  TaskSystem get system => session.taskSystem;
  static const double linkSpeed = VirtualDevice.linkSpeed;
  final _history = <Sample>[];
  late List<(WinWindow, String, bool, bool)> _windows;
  late List<ProcessInfo> _processes;
  late List<TaskRow> _apps;
  late Usage _usage;
  final _pinned = List<double>.filled(cores, 0);
  double _services = 0, _dataRate = 0;
  int _tick = 0, _partial = 0;
  bool _disposed = false;

  List<ProcessInfo> get processes => _processes;
  List<TaskRow> get apps => _apps;
  Iterable<TaskRow> get roots sync* {
    yield* _apps;
    for (final p in processes) {
      if (p.app == null) yield TaskRow.single(p);
    }
  }

  Sample get latest => _history.last;
  List<Sample> get history => List.unmodifiable(_history);
  int get tick => _tick;
  int get threads => processes.fold(0, (count, p) => count + p.threads);
  int get handles => processes.fold(0, (count, p) => count + p.handles);
  double get frequency => latest.frequency;
  Duration get upTime => session.now().difference(session.started);
  bool get connected => session.device.wlan.online;

  static String duration(Duration time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.inHours}:${two(time.inMinutes % 60)}:${two(time.inSeconds % 60)}';
  }

  static String networkSpeed(double value) =>
      value < 1 ? '${(value * 1000).round()} Kbps' : '${value.toStringAsFixed(1)} Mbps';

  /// 不以 window.id.window 查找句柄：open 会先通知列表，再把句柄交回启动者。
  List<(WinWindow, String, bool, bool)> _signature() => [
    for (final window in session.windows.windows)
      if (window.id is AppInstance) (window, window.title, window.minimized, window.active),
  ];

  void _windowsChanged() {
    final next = _signature();
    // 拖动、缩放等只改变矩形的操作不触发整张进程表的计算。
    if (listEquals(next, _windows)) return;
    _windows = next;
    refresh();
  }

  int? pidFor(TaskService service) => system.pidFor(service);

  /// 停止和重启只改变示例服务的进程映射；受保护项在命令层和数据层均不可终止。
  bool setService(TaskService service, bool running, {bool restart = false}) =>
      !_disposed && system.setService(service, running, restart: restart);

  bool configure(int pid, {TaskPriority? priority, int? mask}) {
    if (_disposed) return false;
    final current = processes.where((p) => p.pid == pid).firstOrNull;
    return current != null && system.configure(current, priority: priority, mask: mask);
  }

  /// 处理来自旧菜单的请求时重新按身份核实，避免覆盖新进程或把已关闭窗口重开。
  bool end(TaskRow row, {bool force = false}) {
    if (_disposed || row.locked) return false;
    var changed = false;
    for (final p in row.members) {
      if (_disposed) break;
      final current = processes.where((info) => info.pid == p.pid).firstOrNull;
      if (current == null || current.locked) continue;
      if (current.window case final window?) {
        if (window.close(force: force)) changed = true;
      } else if (current.service case final service?) {
        if (setService(service, false)) changed = true;
      } else if (system.stopWorker(current)) {
        changed = true;
      }
    }
    return changed;
  }

  void refresh() {
    if (_disposed) return;
    _rebuild();
    _history.last = _measure(_tick);
    notifyListeners();
  }

  /// 图上永远是一分钟：高速只替换最后半秒，低速补齐遗漏的秒刻度，不改变整张图代表的时间范围。
  void sample(Rate rate, {bool manual = false}) {
    if (_disposed || rate == Rate.paused && !manual) return;
    final elapsed = manual ? 1000 : rate.milliseconds;
    _partial += elapsed;
    final seconds = _partial ~/ 1000;
    _partial %= 1000;
    _tick += seconds;
    _rebuild();
    if (seconds == 0) {
      _history.last = _measure(_tick);
    } else {
      _history.removeRange(0, seconds);
      for (var i = seconds - 1; i >= 0; i--) {
        _history.add(_measure(_tick - i));
      }
    }
    notifyListeners();
  }

  /// 相同的时间和进程身份总能产生相同的样本，排序、打开菜单和重绘不产生额外的跳动。
  static double _noise(int key, int step) {
    final f = math.sin((key + 191) * 12.9898 + (step + 67) * 78.233) * 43758.5453;
    return f - f.floor();
  }

  Usage _load(
    int pid,
    double memory,
    double weight, {
    bool paused = false,
    bool transfer = false,
    bool graphics = false,
  }) {
    final moment = _tick * 2 + (_partial >= 500 ? 1 : 0);
    final a = _noise(pid, moment), b = _noise(pid + 7, moment);
    final small = weight <= .4;
    final cpu = paused || small && a < .91 ? 0.0 : weight * (.12 + a * a * .96 + (b > .94 ? 1.35 : 0));
    final policy = system.policy(pid);
    final share = policy.mask == ProcessPolicy.all ? 1.0 : policy.count / cores;
    return Usage(
      cpu: math.min(share * 100, cpu * policy.priority.weight * math.sqrt(share)),
      memory: memory == 0 ? 0 : memory * (.994 + _noise(pid, moment ~/ 6) * .013),
      disk: paused || a < .64 ? 0 : weight * b * b * .26,
      network: paused || !transfer || !connected ? 0 : b * b * (a > .92 ? 16 : 2.7),
      gpu: paused || !graphics ? 0 : weight * (.4 + a) * 1.56,
    );
  }

  void _rebuild() {
    final list = <ProcessInfo>[];
    final groups = <DeskApp, List<ProcessInfo>>{};
    for (final (window, _, minimized, active) in _windows) {
      final instance = window.id as AppInstance;
      final app = instance.app;
      final (mem, weight) = switch (app) {
        .explorer => (39.7, 1.1),
        .settings => (61.2, .72),
        .tasks => (28.6, 1.95),
        .resources => (16.4, 1.25),
        .controls => (12.6, .24),
        .edge => (534.3, 3.25),
        .photos => (111.6, 1.98),
        .terminal => (7.6, .23),
        .projects => (76.1, 1.04),
        .notepad => (5.6, .15),
        .run => (3.7, .1),
        .calculator => (13.9, .2),
        .calendar => (34.8, .3),
      };
      final process = ProcessInfo(
        pid: instance.pid,
        name: app.title,
        executable: app.process,
        group: .apps,
        icon: app.asset,
        app: app,
        window: window,
        usage: _load(
          instance.pid,
          mem,
          weight *
              (active
                  ? 1.45
                  : minimized
                  ? .18
                  : .85),
          transfer: app == .edge,
          graphics: app == .edge || app == .photos,
        ),
      );
      list.add(process);
      (groups[app] ??= []).add(process);
    }

    for (final group in [TaskGroup.background, TaskGroup.windows]) {
      for (final worker in group == TaskGroup.background ? WorkerCatalog.background : WorkerCatalog.windows) {
        if (system.stopped(worker.pid)) continue;
        list.add(
          ProcessInfo(
            pid: worker.pid,
            name: worker.name,
            executable: worker.executable,
            group: group,
            icon: worker.icon,
            locked: worker.protected || group == TaskGroup.windows,
            suspended: worker.paused,
            usage: _load(
              worker.pid,
              worker.memory,
              worker.weight * (session.prefs.gameMode && group == .background ? .45 : 1),
              paused: worker.paused,
              graphics: worker.executable == 'dwm.exe',
              transfer: worker.executable == 'OneDrive.exe',
            ),
          ),
        );
      }
    }
    for (final service in TaskService.values) {
      final pid = pidFor(service);
      if (pid == null) continue;
      list.add(
        ProcessInfo(
          pid: pid,
          name: service.display,
          executable: service.executable,
          group: .windows,
          icon: 'control_panel',
          locked: service.locked,
          service: service,
          usage: _load(pid, 3.6 + pid % 20, .28, transfer: service == .update),
        ),
      );
    }
    final total = list.fold(const Usage(), (sum, p) => sum + p.usage);
    // 先为指定相关性的进程预留核心。多个进程挤在同一核心时只压缩受限进程，
    // 不把超额部分偷偷转给不允许使用的核心，也不增加桌面总用量。
    _pinned.fillRange(0, cores, 0);
    for (final p in list) {
      final policy = system.policy(p.pid);
      if (policy.mask == ProcessPolicy.all || p.usage.cpu == 0) continue;
      final part = p.usage.cpu * cores / policy.count;
      for (var i = 0; i < cores; i++) {
        if (policy.includes(i)) _pinned[i] += part;
      }
    }
    final factor = Usage(
      cpu: 100 / math.max(100, total.cpu),
      memory: (usable - 3576) / math.max(usable - 3576, total.memory),
      network: linkSpeed / math.max(linkSpeed, total.network),
      gpu: 100 / math.max(100, total.gpu),
    );
    // 大量打开窗口时保持单行相加与资源总量一致。
    final pinFactor = math.min(factor.cpu, 100 / math.max(100, _pinned.reduce(math.max)));
    if (pinFactor < 1) {
      for (var i = 0; i < cores; i++) {
        _pinned[i] *= pinFactor;
      }
    }
    if (pinFactor < 1 || factor.memory < 1 || factor.network < 1 || factor.gpu < 1) {
      for (var i = 0; i < list.length; i++) {
        final p = list[i], u = p.usage;
        list[i] = ProcessInfo(
          pid: p.pid,
          name: p.name,
          executable: p.executable,
          group: p.group,
          icon: p.icon,
          app: p.app,
          window: p.window,
          service: p.service,
          locked: p.locked,
          suspended: p.suspended,
          usage: Usage(
            cpu: u.cpu * (system.policy(p.pid).mask == ProcessPolicy.all ? factor.cpu : pinFactor),
            memory: u.memory * factor.memory,
            disk: u.disk,
            network: u.network * factor.network,
            gpu: u.gpu * factor.gpu,
          ),
        );
      }
      groups.clear();
      for (final p in list) {
        if (p.app case final app?) (groups[app] ??= []).add(p);
      }
    }
    // 初始化一分钟的历史、低速采样补点时，不重复遍历进程列表。
    _usage = const Usage();
    _services = _dataRate = 0;
    for (final process in list) {
      _usage += process.usage;
      if (process.service != null) _services += process.usage.cpu;
      if (process.usage.disk > 0 && process.diskPath.startsWith('D:')) _dataRate += process.usage.disk;
    }
    _processes = List.unmodifiable(list);
    _apps = List.unmodifiable([for (final e in groups.entries) TaskRow.app(e.key, List.unmodifiable(e.value))]);
  }

  /// 其余负载按当前秒的权重分配，已满的核心退出下轮。即使在饱和时，
  /// 八个核心的平均数也等于 CPU 总表。保存每个时点的分配，不用新策略改写旧曲线。
  List<double> _processors(double total, int tick) {
    final loads = tick == _tick ? _pinned.toList() : List<double>.filled(cores, 0);
    final weights = [for (var i = 0; i < cores; i++) .27 + 1.46 * _noise(i, tick)];
    var rest = total * cores - loads.reduce((a, b) => a + b);
    for (var pass = 0; pass < cores && rest > 1e-9; pass++) {
      var weight = 0.0;
      for (var i = 0; i < cores; i++) {
        if (loads[i] < 100) weight += weights[i];
      }
      if (weight == 0) break;
      final unit = rest / weight;
      for (var i = 0; i < cores; i++) {
        final take = math.min(100 - loads[i], unit * weights[i]);
        rest -= take;
        loads[i] += take;
      }
    }
    return List.unmodifiable(loads);
  }

  Sample _measure(int tick) {
    final usage = _usage;
    final n = _noise(600, tick), m = _noise(23, tick);
    final now = tick == _tick;
    final cpu = now ? usage.cpu : usage.cpu * (.38 + n * .74) + math.max(0, m - .84) * 197;
    final bytes = 3576 + usage.memory + (now ? 0 : 110 * math.sin(tick * .2) + n * 39);
    final network = connected ? usage.network * (now ? 1.0 : n * 1.6) : 0.0;
    final system = (usage.disk - _dataRate) * (now ? 1 : .2 + 1.6 * m);
    final data = now ? _dataRate : _dataRate * n + math.max(0, n - .81) * 7;
    return Sample(
      cpu: cpu.clamp(0, 100),
      processors: _processors(cpu.clamp(0, 100), tick),
      serviceCpu: now ? _services : math.min(cpu, _services * (.4 + n) + math.max(0, m - .74) * 16),
      frequency: 1.42 + math.min(2.86, cpu * .081 + _noise(25, tick) * .54),
      diskMBps: system + data,
      dataMBps: data,
      memory: bytes.clamp(0, usable),
      systemDisk: (system * 5 + 1.4 * n + math.max(0, m - .92) * 520).clamp(0, 100),
      dataDisk: (data * 18).clamp(0, 100),
      sent: network * Sample.sendFraction,
      received: network * (1 - Sample.sendFraction),
      gpu: (usage.gpu * (now ? 1.0 : .5 + n) + math.max(0, m - .91) * 53).clamp(0, 100),
    );
  }

  List<double> series(Resource resource) => [for (final item in _history) item.read(resource)];
  List<double> cpuSeries(int index) {
    assert(index >= 0 && index < cores);
    return [for (final sample in _history) sample.processors[index]];
  }

  @override
  void dispose() {
    _disposed = true;
    session.windows.removeListener(_windowsChanged);
    system.removeListener(refresh);
    session.prefs.removeListener(refresh);
    session.device.wlan.removeListener(refresh);
    super.dispose();
  }
}
