import 'dart:math' as math;

import '../desktop/device.dart';
import '../desktop/session.dart';
import 'catalog.dart';
import 'model.dart';

/// 分页只是同一批进程快照的投影，切页不会丢失 PID 筛选或重新启动采样。
enum MonitorPage {
  overview('概述', [.cpu, .disk, .network, .memory]),
  cpu('CPU', [.cpu, .services, .handles, .modules]),
  memory('内存', [.memory, .physical]),
  disk('磁盘', [.disk, .files, .storage]),
  network('网络', [.network, .traffic, .connections, .ports]);

  const MonitorPage(this.title, this.sections);
  final String title;
  final List<MonitorSection> sections;
}

/// 列的逻辑宽度。自适应列先保留最小宽度，剩余空间才分给文件名、描述等长文本。
class const MonitorColumn(
  final String label,
  final double width, {
  final bool flex = false,
  final bool number = false,
  final int decimals = 0,
});

enum MonitorSection {
  cpu('进程', [
    _image,
    _pid,
    MonitorColumn('描述', 65),
    MonitorColumn('状态', 64),
    MonitorColumn('线程数', 54, number: true),
    _cpu,
    _average,
  ], sort: 6),
  services('服务', [
    MonitorColumn('名称', 116, flex: true),
    _pid,
    MonitorColumn('描述', 112, flex: true),
    MonitorColumn('状态', 76),
    _cpu,
    _average,
  ], sort: 5),
  handles('关联的句柄', [_image, _pid, MonitorColumn('类型', 66), MonitorColumn('句柄名称', 226, flex: true)]),
  modules('关联的模块', [_image, _pid, MonitorColumn('模块名称', 112), MonitorColumn('路径', 246, flex: true)]),
  memory('进程', [
    _image,
    _pid,
    MonitorColumn('硬错误/秒', 82, number: true),
    MonitorColumn('提交 (KB)', 85, number: true),
    MonitorColumn('工作集 (KB)', 94, number: true),
    MonitorColumn('可共享 (KB)', 92, number: true),
    MonitorColumn('专用 (KB)', 83, number: true),
  ], sort: 4),
  physical('物理内存', []),
  disk('具有磁盘活动的进程', [_image, _pid, _read, _write, _total], sort: 4),
  files('磁盘活动', [
    _image,
    _pid,
    MonitorColumn('文件', 206, flex: true),
    _read,
    _write,
    _total,
    MonitorColumn('响应时间 (毫秒)', 120, number: true, decimals: 1),
  ], sort: 5),
  storage('存储', [
    MonitorColumn('逻辑磁盘', 90),
    MonitorColumn('物理磁盘', 92, flex: true),
    MonitorColumn('活动时间 (%)', 98, number: true),
    MonitorColumn('可用空间 (MB)', 112, number: true),
    MonitorColumn('总空间 (MB)', 108, number: true),
  ]),
  network('具有网络活动的进程', [_image, _pid, _sent, _received, _total], sort: 4),
  traffic('网络活动', [_image, _pid, MonitorColumn('地址', 122, flex: true), _sent, _received, _total], sort: 5),
  connections('TCP 连接', [
    _image,
    _pid,
    MonitorColumn('本地地址', 107),
    MonitorColumn('本地端口', 74, number: true),
    MonitorColumn('远程地址', 112),
    MonitorColumn('远程端口', 74, number: true),
    MonitorColumn('延迟 (毫秒)', 101, number: true),
  ]),
  ports('侦听端口', [
    _image,
    _pid,
    MonitorColumn('地址', 112),
    MonitorColumn('端口', 68, number: true),
    MonitorColumn('协议', 64),
    MonitorColumn('防火墙状态', 128, flex: true),
  ]);

  const MonitorSection(this.title, this.columns, {this.sort});
  final String title;
  final List<MonitorColumn> columns;
  final int? sort;
  bool get main => this == cpu || this == memory || this == disk || this == network;
  String label(MonitorPage page) => page != .overview
      ? title
      : switch (this) {
          cpu => 'CPU',
          disk => '磁盘',
          network => '网络',
          memory => '内存',
          _ => title,
        };
  static const _image = MonitorColumn('映像', 150, flex: true);
  static const _pid = MonitorColumn('PID', 48, number: true);
  static const _cpu = MonitorColumn('CPU', 48, number: true);
  static const _average = MonitorColumn('平均 CPU', 73, number: true, decimals: 2);
  static const _read = MonitorColumn('读取 (字节/秒)', 105, number: true);
  static const _write = MonitorColumn('写入 (字节/秒)', 105, number: true);
  static const _sent = MonitorColumn('发送 (字节/秒)', 105, number: true);
  static const _received = MonitorColumn('接收 (字节/秒)', 105, number: true);
  static const _total = MonitorColumn('总数 (字节/秒)', 105, number: true);
}

/// 同一进程可以打开多个句柄，用 (PID, 类型) 而不是行号区分。数字不预先格式化，以保留数值排序。
class const MonitorLine(final Object key, final ProcessInfo? process, final List<Object> values) {
  Map<String, Object?> toRow() => {
    'id': key,
    'line': this,
    for (final (index, value) in values.indexed) '$index': value,
  };

  String text(int index, MonitorColumn field) {
    final value = values[index];
    if (value is! num) return '$value';
    return value.toStringAsFixed(field.decimals);
  }
}

/// 对同一秒内的多次刷新只保留最新快照。低速模式补齐整秒，按 PID 维护至多一分钟。
class _CpuWindow {
  final _values = <double>[];
  int? _last;
  void add(int now, double value) {
    final delta = (now - (_last ?? now - 1)).clamp(0, 60);
    if (delta == 0) {
      _values.last = value;
    } else {
      for (var i = 0; i < delta; i++) {
        _values.add(value);
      }
      if (_values.length > 60) _values.removeRange(0, _values.length - 60);
    }
    _last = now;
  }

  double get average => _values.reduce((a, b) => a + b) / _values.length;
}

/// 只读取示例桌面自身窗口的文件名、虚拟服务和设备数据。不枚举宿主的句柄、进程或网络。
class ResourceReport {
  ResourceReport(this.monitor) {
    sync();
  }

  final TaskMonitor monitor;
  final checked = <int>{};
  final _cpu = <int, _CpuWindow>{};
  String handleQuery = '';

  void sync() {
    final alive = {for (final p in monitor.processes) p.pid};
    checked.retainAll(alive);
    _cpu.removeWhere((pid, _) => !alive.contains(pid));
    for (final p in monitor.processes) {
      (_cpu[p.pid] ??= _CpuWindow()).add(monitor.tick, p.usage.cpu);
    }
  }

  void toggle(Iterable<int> pids, bool value) {
    if (value) {
      checked.addAll(pids);
    } else {
      checked.removeAll(pids);
    }
  }

  Iterable<ProcessInfo> get matching =>
      checked.isEmpty ? monitor.processes : monitor.processes.where((p) => checked.contains(p.pid));

  /// 按 MB 分区，保留给硬件的部分不重复算入“正在使用”。五项严格相加等于物理安装量。
  ({int reserved, int used, int modified, int standby, int free}) get physical {
    final used = monitor.latest.memory.round();
    final available = TaskMonitor.usable.toInt() - used;
    final modified = math.min(available, 93 + monitor.tick % 23);
    final standby = ((available - modified) * .61).round();
    return (
      reserved: (TaskMonitor.installed - TaskMonitor.usable).toInt(),
      used: used,
      modified: modified,
      standby: standby,
      free: available - standby - modified,
    );
  }

  List<MonitorLine> rows(MonitorSection section) => _rows(section).toList(growable: false);

  Iterable<MonitorLine> _rows(MonitorSection section) sync* {
    if (section == .physical) return;
    if (section == .storage) {
      final files = monitor.session.files;
      for (final (index, disk) in [files.system, files.data].indexed) {
        yield MonitorLine(disk, null, [
          disk.address!,
          '磁盘 $index',
          index == 0 ? monitor.latest.systemDisk : monitor.latest.dataDisk,
          disk.freeBytes >> 20,
          disk.driveBytes >> 20,
        ]);
      }
      return;
    }
    final search = handleQuery.trim().toLowerCase();
    if (checked.isEmpty && (section == .modules || section == .handles && search.isEmpty)) return;
    for (final p in section.main ? monitor.processes : matching) {
      final pid = p.pid;
      final use = p.usage;
      final app = p.window?.id as AppInstance?;
      final exe = p.executable;
      MonitorLine line(List<Object> rest) => MonitorLine(pid, p, [exe, pid, ...rest]);
      switch (section) {
        case .cpu:
          yield line([p.name, p.status, p.threads, use.cpu, _cpu[pid]!.average]);
        case .services:
          if (p.service case final svc?) {
            yield MonitorLine(pid, p, [svc.code, pid, svc.title, p.status, use.cpu, _cpu[pid]!.average]);
          }
        case .handles:
          final handles = <String, String>{
            if (app != null) 'Window': p.title,
            if (app?.file case final entry?) 'File': entry.path,
            if (p.service case final svc?) 'Service': svc.code,
            'Event': '\\Sessions\\1\\BaseNamedObjects\\$exe.$pid',
            'Key': '\\REGISTRY\\MACHINE\\SOFTWARE\\$exe',
          };
          for (final entry in handles.entries) {
            if (search.isNotEmpty && !entry.value.toLowerCase().contains(search)) continue;
            yield MonitorLine((pid, entry.key), p, [exe, pid, entry.key, entry.value]);
          }
        case .modules:
          for (final module in [
            'ntdll.dll',
            'kernel32.dll',
            if (p.user) 'user32.dll',
            if (p.service != null) 'advapi32.dll',
          ]) {
            yield MonitorLine((pid, module), p, [exe, pid, module, 'C:\\Windows\\System32\\$module']);
          }
        case .memory:
          final kb = (use.memory * 1024).round();
          final shared = (kb * (.15 + (pid % 5) * .04)).round();
          yield line([(use.disk * 11).round(), (kb * 1.26).round(), kb, shared, kb - shared]);
        case .disk || .files:
          if (use.disk == 0 && !checked.contains(pid)) continue;
          final total = (use.disk * 1048576).round();
          final read = (total * Sample.readFraction).round();
          yield line([
            if (section == .files) p.diskPath,
            read,
            total - read,
            total,
            if (section == .files) use.disk * 1.4,
          ]);
        case .network || .traffic || .connections:
          if (use.network == 0 && (section != .network || !checked.contains(pid))) continue;
          final total = (use.network * 125000).round();
          final sent = (total * Sample.sendFraction).round();
          // 保留给文档示例使用的地址段；不会发起连接。
          final remote = '192.0.2.${pid % 250 + 1}';
          if (section == .connections) {
            yield line([VirtualDevice.ip, 49152 + pid % 16384, remote, 443, 11 + pid % 35]);
          } else {
            yield line([if (section == .traffic) remote, sent, total - sent, total]);
          }
        case .ports:
          if (p.service == .network || p.service == .time || p.service == .spooler) {
            final tcp = p.service == .spooler;
            yield line([
              '0.0.0.0',
              tcp
                  ? 135
                  : p.service == .network
                  ? 68
                  : 123,
              tcp ? 'TCP' : 'UDP',
              '允许，仅限本地',
            ]);
          }
        case .physical || .storage:
          break;
      }
    }
  }
}
