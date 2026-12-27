import 'dart:async';

import 'package:flutter/foundation.dart';

import '../files/store.dart';
import 'catalog.dart';
import 'network.dart';
import 'preferences.dart';

/// 以下外设仅用于示例会话：蓝牙、投影、网络与权限不会连接或探测真实设备。
enum Peripheral {
  headset('Surface Headphones 2', '音频', .audio),
  mouse('Microsoft Bluetooth Mouse', '鼠标、键盘和笔', .input),
  keyboard('Designer Compact Keyboard', '鼠标、键盘和笔', .input),
  phone('Android 手机', '其他设备', .mobile),
  display('客厅显示器', '无线显示器', .projection),
  printer('办公室打印机', '打印机', .printer);

  const Peripheral(this.nameOnDevice, this.category, this.type);
  final String nameOnDevice, category;
  final PeripheralKind type;
}

enum PeripheralKind { input, audio, mobile, projection, printer }

enum UpdatePhase { idle, checking, offline, available, installing, ready, current, paused }

enum DeviceAccess { location, camera, microphone }

enum MediaAction { open, ask, ignore }

/// 会话拥有模拟设备的状态，不依赖设置窗口的生命周期。
/// [change] 合并一次操作中的多处更新。外层桌面只订阅 [DesktopPreferences] 的公共选项。
class VirtualDevice extends ChangeNotifier {
  VirtualDevice(this.prefs, this.now, {this.onRestartNeeded}) : wlan = VirtualNetwork(prefs, now);
  final DesktopPreferences prefs;
  final VirtualNetwork wlan;
  final DateTime Function() now;
  final VoidCallback? onRestartNeeded;
  static const cpu = 'Intel(R) Core(TM) i7-1165G7 @ 2.80GHz';
  static const gpu = 'Intel(R) Iris(R) Xe Graphics';
  static const wifi = 'Intel(R) Wi-Fi 6 AX201 160MHz';
  static const ip = '192.0.2.15';
  static const ip6 = '2001:db8::15';
  static const protocol = '802.11ac';
  static const linkSpeed = 100.0;
  String name = 'DESKTOP-WIN10';
  int revision = 4046;
  String get version => '19045.$revision';

  /// 显示和声音。
  double refreshRate = 60;
  String output = '扬声器 (Realtek(R) Audio)';
  String input = '麦克风阵列 (Realtek(R) Audio)';
  bool hdr = false, mono = false;
  int micLevel = 78;
  final Map<DeskApp, double> volumes = {};
  List<String> get outputs => [
    '扬声器 (Realtek(R) Audio)',
    '显示器 (英特尔显示器音频)',
    if (connected(.headset)) Peripheral.headset.nameOnDevice,
  ];
  List<String> get inputs => ['麦克风阵列 (Realtek(R) Audio)', if (connected(.headset)) '耳机麦克风'];
  String get activeOutput => outputs.contains(output) ? output : outputs.first;
  String get activeInput => inputs.contains(input) ? input : inputs.first;
  bool savingStorage = false;
  int cleanupDays = 30;
  int savingLevel = 20;
  final Set<Peripheral> detached = {};
  final Set<Peripheral> paired = {.mouse};
  bool connected(Peripheral item) =>
      paired.contains(item) &&
      !detached.contains(item) &&
      switch (item.type) {
        .printer || .projection => prefs.network != null,
        _ => prefs.bluetooth,
      };
  String printer = 'Microsoft Print to PDF';
  List<String> get printers => [
    'Microsoft Print to PDF',
    'Microsoft XPS Document Writer',
    if (paired.contains(Peripheral.printer)) Peripheral.printer.nameOnDevice,
  ];
  bool canPair(Peripheral item) => switch (item.type) {
    .printer || .projection => prefs.network != null,
    _ => prefs.bluetooth,
  };
  void pair(Peripheral item, bool value) {
    if (value && !canPair(item)) return;
    change(() {
      detached.remove(item);
      if (value) {
        paired.add(item);
      } else {
        paired.remove(item);
        if (item == .display) project = false;
        if (item == .phone) linkedPhone = null;
        if (item == .headset) {
          output = outputs.first;
          input = inputs.first;
        }
        if (!printers.contains(printer)) printer = printers.first;
      }
    });
  }

  /// 断开保留配对；关闭无线电时通过 [connected] 暂时隐藏音频端点。
  void connect(Peripheral item, bool on) {
    if (!paired.contains(item) || on && !canPair(item)) return;
    change(() {
      if (on) {
        detached.remove(item);
      } else {
        detached.add(item);
        if (item == .display) project = false;
      }
    });
  }

  bool nearbySharing = false, onlyMyDevices = true;
  Entry? receiveFolder;
  String? linkedPhone;
  String mobilePlatform = 'Android';
  bool project = false;
  bool projectOnlyAC = true;
  bool remoteSession = false;
  bool spelling = true, showSuggestions = false;
  bool autoPlay = true;
  MediaAction onInsert = MediaAction.open;
  bool capturePointer = true;
  bool captureWindow = true;
  Entry? captureFolder;
  Entry captureLocation(FileStore fs) => captureFolder ?? fs.captures;
  bool locationServices = false;
  static const cities = ['北京', '上海', '广州', '深圳', '成都', '杭州', '武汉', '南京'];
  String location = cities.first;
  final lastAccess = <(DeviceAccess, DeskApp), DateTime>{};
  final Map<DeviceAccess, bool> access = {.camera: true, .microphone: true, .location: false};
  final Map<DeviceAccess, Set<DeskApp>> denied = {for (final type in DeviceAccess.values) type: {}};
  bool accepts(DeviceAccess type, DeskApp app) =>
      access[type] == true && !denied[type]!.contains(app) && (type != .location || locationServices);

  /// 成功访问才更新历史。只用示例传感器，永不申请宿主权限。
  bool requestSample(DeviceAccess type, DeskApp app) {
    if (!accepts(type, app) || !prefs.installed(app)) return false;
    change(() => lastAccess[(type, app)] = now());
    return true;
  }

  bool allowRestartReminder = true;
  UpdatePhase _phase = UpdatePhase.idle;
  UpdatePhase get phase => _phase == .paused && !now().isBefore(pausedUntil!) ? .idle : _phase;
  Timer? _timer;
  DateTime? checked, installed, pausedUntil;
  DateTime? scanned;
  int scannedCount = 0;
  List<Entry> findings = const [];
  Timer? _scan;
  bool get scanning => _scan != null;
  Entry? backupDestination;
  final snapshots = <Entry>[];
  Entry? get backupFolder => snapshots.firstOrNull;
  bool get updating => phase == .checking || phase == .installing;

  void change(VoidCallback commit) {
    commit();
    notifyListeners();
  }

  /// 本地演示更新有检查、离线、下载、待重启和完成几个稳定阶段，不发出网络请求。
  void checkUpdates() {
    if (updating || phase == .ready || phase == .paused) return;
    _timer?.cancel();
    change(() {
      _phase = .checking;
      pausedUntil = null;
    });
    _timer = Timer(
      const Duration(milliseconds: 900),
      () => change(() {
        checked = now();
        _phase = !wlan.online
            ? .offline
            : installed == null
            ? .available
            : .current;
      }),
    );
  }

  void installUpdate() {
    if (phase != .available) return;
    if (!wlan.online) {
      change(() => _phase = .offline);
      return;
    }
    change(() => _phase = .installing);
    _timer = Timer(const Duration(milliseconds: 1800), () {
      change(() {
        _phase = wlan.online ? .ready : .offline;
        if (phase == .ready) wlan.transfer(.settings, 62 * 1024 * 1024);
      });
      if (phase == .ready && allowRestartReminder) onRestartNeeded?.call();
    });
  }

  void pauseUpdates(bool enabled) {
    if (updating || phase == .ready) return;
    _timer?.cancel();
    change(() {
      pausedUntil = enabled ? now().add(const Duration(days: 7)) : null;
      _phase = enabled ? .paused : .idle;
    });
    if (enabled) _timer = Timer(const Duration(days: 7), () => pauseUpdates(false));
  }

  List<Entry> expired(FileStore files) {
    final cutoff = now().subtract(Duration(days: cleanupDays));
    return files.recycle.children.where((e) => e.deletedAt?.isBefore(cutoff) == true).toList();
  }

  void applyRestart() {
    _scan?.cancel();
    _scan = null;
    if (phase != .paused) _timer?.cancel();
    change(() {
      if (phase == .ready) {
        revision++;
        installed = now();
        _phase = .current;
      } else if (updating) {
        _phase = .idle;
      }
      project = false;
      wlan.switchTunnel(null);
    });
  }

  void rollback() {
    if (updating || installed == null) return;
    _timer?.cancel();
    change(() {
      installed = null;
      revision--;
      pausedUntil = null;
      _phase = .idle;
    });
  }

  /// 检查仅覆盖当前内存文件系统中的虚拟程序与快捷方式，绝不声称校验了真实系统。
  void scan(FileStore fs) {
    if (scanning) return;
    _scan = Timer(const Duration(milliseconds: 820), () {
      final invalid = <Entry>[];
      var count = 0;
      for (final item in fs.computer.descendants) {
        if (item.folder) continue;
        count++;
        if (item.kind != .shortcut && item.kind != .app) continue;
        final id = item.target;
        final app = DeskApp.values.where((a) => a.name == id).firstOrNull;
        if (app != null && prefs.installed(app)) continue;
        final target = fs.resolve(id ?? '');
        if (target == null || !fs.available(target) || target.kind == .shortcut || item.kind == .app) invalid.add(item);
      }
      change(() {
        _scan = null;
        scanned = now();
        scannedCount = count;
        findings = invalid;
      });
    });
    notifyListeners();
  }

  void stopScan() {
    _scan?.cancel();
    change(() => _scan = null);
  }

  /// 选择过的位置不可用时明确失败，不能悄悄改写另一块磁盘。
  Entry backupLocation(FileStore fs) => backupDestination ?? fs.resolve(r'D:\备份') ?? fs.data;

  /// 只保留最近八份历史条目的索引，并不删除更早的备份文件。
  Entry backup(FileStore fs) {
    final target = backupLocation(fs);
    if (snapshots.any((e) => e.ancestors.contains(fs.documents))) {
      throw const FileProblem('请先将旧备份移出“文档”。');
    }
    final name = FileStore.formatTime(now()).replaceAll('/', '-').replaceAll(':', '-');
    final snapshot = fs.snapshot(fs.documents, target, name: '文档 $name');
    change(() {
      snapshots.insert(0, snapshot);
      if (snapshots.length > 8) snapshots.removeLast();
    });
    return snapshot;
  }

  /// 恢复采用新目录，避免覆盖用户在拍摄快照后所做的编辑。
  Entry restore(FileStore fs, {Entry? from}) {
    final snapshot = from ?? backupFolder;
    if (snapshot == null || !snapshots.contains(snapshot) || !fs.available(snapshot)) {
      throw const FileProblem('找不到备份，请重新创建。');
    }
    return fs.transfer([snapshot], fs.documents, move: false).single;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scan?.cancel();
    wlan.dispose();
    super.dispose();
  }
}
