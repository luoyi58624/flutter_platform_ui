import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'machine.dart';

/// 进程 I/O 统计包含文件、网络等设备传输，并非物理磁盘或网络占用率。
class const ProcessReading(final ProcessSample process, final double? cpu, final double? read, final double? write);

/// 图表仅保留系统级数据，绝不为每个历史点持有整张进程表。
class const HostUsage({
  required final double? cpu,
  required final double? ram,
  final double? diskRead,
  final double? diskWrite,
  final double? received,
  final double? sent,
});

/// 两次原始快照之差；首帧、计数器回退、进程重建均显示缺失值。
class const HostFrame(final MachineSample sample, final HostUsage usage, final List<ProcessReading> processes) {
  factory HostFrame.between(MachineSample? before, MachineSample now) {
    final elapsed = _delta(now.uptimeMs, before?.uptimeMs);
    final ticks = _delta(now.systemTicks, before?.systemTicks);
    final idle = _delta(now.idleTicks, before?.idleTicks);
    final previous = {
      if (before != null)
        for (final p in before.processes)
          if (p.key.start != null) p.key: p,
    };
    final sameAdapters = now.adapters != null && now.adapters == before?.adapters;

    double? percent(int? delta) {
      if (delta == null || ticks == null || ticks == 0 || elapsed == null || elapsed == 0) return null;
      return (delta * 100 / ticks).clamp(0, 100);
    }

    double? rate(int? current, int? prior) {
      final delta = _delta(current, prior);
      if (delta == null || elapsed == null || elapsed == 0) return null;
      return delta * 1000 / elapsed;
    }

    final readings = <ProcessReading>[];
    for (final p in now.processes) {
      final prior = previous[p.key];
      readings.add(
        .new(
          p,
          percent(_delta(p.cpuTicks, prior?.cpuTicks)),
          rate(p.readBytes, prior?.readBytes),
          rate(p.writtenBytes, prior?.writtenBytes),
        ),
      );
    }
    final validInterval = elapsed != null && elapsed > 0;
    return .new(
      now,
      .new(
        cpu: ticks == null || idle == null || idle > ticks ? null : percent(ticks - idle),
        ram: now.totalRam > 0 ? (100 - now.availableRam * 100 / now.totalRam).clamp(0, 100) : null,
        diskRead: validInterval ? now.diskRead : null,
        diskWrite: validInterval ? now.diskWrite : null,
        received: sameAdapters ? rate(now.received, before?.received) : null,
        sent: sameAdapters ? rate(now.sent, before?.sent) : null,
      ),
      readings,
    );
  }

  static int? _delta(int? value, int? previous) =>
      value == null || previous == null || value < previous ? null : value - previous;
}

/// 可见时每秒采样一次。不重叠、不排积压任务，暂停后不把整段离开时间摊进第一帧。
class HostMonitor(final MachineSource source) extends ChangeNotifier {
  final _history = List<HostUsage?>.filled(60, null, growable: true);
  Timer? _clock;
  int _generation = 0;
  bool _visible = false;
  bool _paused = false;
  bool _busy = false;
  bool _resume = false;
  bool _disposed = false;
  MachineSample? _previous;

  bool get paused => _paused;
  HostFrame? frame;
  String? error;
  int phase = 0;

  /// 固定长度并为采样空档保留缺口，WinHistoryChart 不在缺口处连线。
  List<double> series(double? Function(HostUsage) value) => [
    for (final point in _history) point == null ? double.nan : value(point) ?? double.nan,
  ];

  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    _schedule();
  }

  void togglePause() {
    _paused = !_paused;
    _schedule();
    notifyListeners();
  }

  void _schedule() {
    _generation++;
    _clock?.cancel();
    _clock = null;
    _previous = null;
    _resume = false;
    if (!_visible || _paused || _disposed) return;
    if (_busy) {
      _resume = true;
    } else {
      unawaited(refresh());
    }
    _clock = Timer.periodic(const .new(seconds: 1), (_) => unawaited(refresh()));
  }

  /// 暂停自动更新时仍可用 F5 手动更新一次。
  Future<void> refresh() async {
    if (_busy || !_visible || _disposed) return;
    final generation = _generation;
    _busy = true;
    try {
      final data = await source.sample();
      if (generation != _generation) return;
      final next = HostFrame.between(_previous, data);
      final last = frame?.sample.uptimeMs;
      // 手动刷新不应把 60 秒图挤成 60 次点击。同一秒内只替换最右侧读数。
      final steps = last == null ? 1 : (data.uptimeMs ~/ 1000 - last ~/ 1000).clamp(0, _history.length);
      if (steps > 0) {
        _history.removeRange(0, steps);
        for (var i = 1; i < steps; i++) {
          _history.add(null);
        }
        _history.add(next.usage);
        phase += steps;
      } else {
        _history.last = next.usage;
      }
      _previous = data;
      frame = next;
      error = null;
      notifyListeners();
    } on Exception catch (reason) {
      if (generation != _generation) return;
      _previous = null;
      error = reason is MachineProblem ? reason.message : '暂时无法读取系统计数器。';
      notifyListeners();
    } finally {
      _busy = false;
      if (_resume) {
        _resume = false;
        unawaited(refresh());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _resume = false;
    _clock?.cancel();
    super.dispose();
  }
}
