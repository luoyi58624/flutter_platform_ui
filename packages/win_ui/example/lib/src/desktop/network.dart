import 'package:flutter/foundation.dart';

import 'catalog.dart';
import 'preferences.dart';

/// 一个 SSID 的本地配置。切换无线网络不会把私人网络或按流量计费的标记带到别处。
class WlanProfile {
  WlanProfile({this.private = false, this.metered = false});
  bool private, metered;
}

/// 单位为字节；按流量计费的部分是总量的子集。
typedef Traffic = ({int bytes, int metered});

/// 虚拟 WLAN、VPN 和流量账本。设置与任务管理器读取同一份快照。
///
/// 不监听宿主流量，也没有轮询计时器。对浏览器等长连接程序，只在启动、退出、
/// 断网及计费模式改变时结算上一段；查询时叠加至当前时刻的差值。
class VirtualNetwork extends ChangeNotifier {
  VirtualNetwork(this._prefs, this._now) {
    _sync();
    _prefs.addListener(_sync);
  }

  final DesktopPreferences _prefs;
  final DateTime Function() _now;
  final profiles = <String, WlanProfile>{
    for (final name in DesktopPreferences.networks) name: WlanProfile(private: name == '家庭网络', metered: name == '移动热点'),
  };
  final _connections = <String>[];
  final _open = <DeskApp, int>{};
  final _ledger = <DeskApp, Traffic>{};
  DateTime? _since;
  bool _metered = false;
  String? _ssid;
  String? _tunnel;
  DateTime? resetAt;

  String? get name => _prefs.wifi && !_prefs.airplane ? _prefs.network : null;
  WlanProfile? get profile => profiles[name];
  List<String> get connections => List.unmodifiable(_connections);
  String? get tunnel => _tunnel;
  bool get online => name != null;
  bool get _record => _prefs.trackUsage && online;
  static const _rates = {DeskApp.edge: 45056};
  static const _entry = {DeskApp.edge: 3355443};

  /// 只接受目录中的虚拟网络，飞行模式下必须先打开无线电。
  bool connect(String? ssid) {
    if (ssid != null && (!_prefs.wifi || _prefs.airplane || !profiles.containsKey(ssid))) return false;
    _prefs.update((p) => p.network = ssid);
    return true;
  }

  void configure({bool? metered, bool? private}) {
    final value = profile;
    if (value == null) return;
    value.private = private ?? value.private;
    value.metered = metered ?? value.metered;
    _sync();
    notifyListeners();
  }

  String? validate(String name) {
    final value = name.trim();
    if (value.isEmpty || value.length > 48) return '连接名称需要包含 1 至 48 个字符。';
    if (_connections.any((e) => e.toLowerCase() == value.toLowerCase())) return '已存在同名连接。';
    return null;
  }

  bool add(String name) {
    if (validate(name) != null) return false;
    _connections.add(name.trim());
    notifyListeners();
    return true;
  }

  bool switchTunnel(String? value) {
    if (value != null && (!online || !_connections.contains(value))) return false;
    _tunnel = value;
    notifyListeners();
    return true;
  }

  void remove(String value) {
    if (!_connections.remove(value)) return;
    if (_tunnel == value) _tunnel = null;
    notifyListeners();
  }

  void _sync() {
    final next = name;
    final metered = profile?.metered ?? false;
    if (_ssid == next && _metered == metered && (_since != null) == _record) return;
    final time = _now();
    _settle(time);
    if (_ssid != next) _tunnel = null;
    _ssid = next;
    _metered = metered;
    _since = _record ? time : null;
  }

  Traffic _sample(DeskApp app, DateTime now) {
    final fixed = _ledger[app] ?? (bytes: 0, metered: 0);
    final start = _since;
    if (start == null || !now.isAfter(start)) return fixed;
    final bytes = (_rates[app] ?? 0) * (_open[app] ?? 0) * now.difference(start).inMilliseconds ~/ 1000;
    return (bytes: fixed.bytes + bytes, metered: fixed.metered + (_metered ? bytes : 0));
  }

  void _settle(DateTime time) {
    if (_since == null) return;
    for (final app in _open.keys) {
      _ledger[app] = _sample(app, time);
    }
    _since = time;
  }

  Traffic usage(DeskApp app) => _sample(app, _now());
  int get total => DeskApp.values.fold(0, (n, app) => n + usage(app).bytes);

  void opened(DeskApp app) {
    if (!_rates.containsKey(app)) return;
    _settle(_now());
    _open[app] = (_open[app] ?? 0) + 1;
    transfer(app, _entry[app] ?? 0);
  }

  void closed(DeskApp app) {
    final count = _open[app];
    if (count == null) return;
    _settle(_now());
    if (count == 1) {
      _open.remove(app);
    } else {
      _open[app] = count - 1;
    }
    notifyListeners();
  }

  void transfer(DeskApp app, int bytes) {
    if (!_record || bytes <= 0) return;
    final prev = _ledger[app] ?? (bytes: 0, metered: 0);
    _ledger[app] = (bytes: prev.bytes + bytes, metered: prev.metered + (_metered ? bytes : 0));
    notifyListeners();
  }

  void reset() {
    resetAt = _now();
    _ledger.clear();
    _since = _record ? resetAt : null;
    notifyListeners();
  }

  @override
  void dispose() {
    _prefs.removeListener(_sync);
    super.dispose();
  }
}
