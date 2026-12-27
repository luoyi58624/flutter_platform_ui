import 'package:flutter/foundation.dart';

import 'catalog.dart';

/// 只影响虚拟负载分配。选项从高到低排列，与详细信息的上下文菜单一致。
enum TaskPriority {
  realtime('实时', 1.48),
  high('高', 1.28),
  above('高于正常', 1.12),
  normal('正常', 1),
  below('低于正常', .83),
  low('低', .62);

  const TaskPriority(this.title, this.weight);
  final String title;
  final double weight;
}

enum ServiceStart {
  auto('自动'),
  manual('手动'),
  disabled('禁用');

  const ServiceStart(this.title);
  final String title;
}

/// 处理器相关性使用位掩码表示；每个新 PID 默认允许运行在全部逻辑处理器上。
class const ProcessPolicy({final TaskPriority priority = .normal, final int mask = all}) {
  static const cores = 8, all = (1 << cores) - 1;
  bool includes(int index) => mask & 1 << index != 0;
  int get count {
    var n = 0;
    for (var i = 0; i < cores; i++) {
      if (includes(i)) n++;
    }
    return n;
  }

  String get processors => mask == all
      ? '所有处理器'
      : [
          for (var i = 0; i < cores; i++)
            if (includes(i)) 'CPU $i',
        ].join('、');
}

/// 虚拟会话唯一的进程控制面。监视器独立采样，但设置、进程退出和服务启停立即广播。
/// 只保存例外值，退出时释放以 PID 索引的策略；模拟重启仅保留服务启动类型。
class TaskSystem extends ChangeNotifier {
  TaskSystem(this._allocate);
  final int Function() _allocate;
  final _pids = <TaskService, int?>{};
  final _startup = <TaskService, ServiceStart>{};
  final _stopped = <int>{};
  final _policies = <int, ProcessPolicy>{};

  int? pidFor(TaskService service) => _pids.containsKey(service) ? _pids[service] : service.initialPid;
  bool stopped(int pid) => _stopped.contains(pid);
  ProcessPolicy policy(int pid) => _policies[pid] ?? const ProcessPolicy();

  ServiceStart startType(TaskService service) => _startup[service] ?? (service.initialPid == null ? .manual : .auto);

  /// 更改启动类型不强制中断正在运行的服务。禁用后不能启动或重新启动。
  bool setStartType(TaskService service, ServiceStart type) {
    if (service.locked || startType(service) == type) return false;
    _startup[service] = type;
    notifyListeners();
    return true;
  }

  bool canStart(TaskService service) => !service.locked && startType(service) != .disabled;

  bool setService(TaskService service, bool running, {bool restart = false}) {
    final current = pidFor(service);
    if (service.locked || running && !canStart(service) || restart && (!running || current == null)) return false;
    if (!restart && (current != null) == running) return false;
    if (current != null) forget(current);
    _pids[service] = running ? _allocate() : null;
    notifyListeners();
    return true;
  }

  /// 只接受由监视器按 PID 重新确认的当前快照，不把菜单打开时的对象当作存活凭据。
  bool configure(ProcessInfo process, {TaskPriority? priority, int? mask}) {
    if (process.locked || stopped(process.pid) || process.window?.closed == true) return false;
    if (process.service case final service? when pidFor(service) != process.pid) return false;
    final old = policy(process.pid);
    final next = ProcessPolicy(priority: priority ?? old.priority, mask: mask ?? old.mask);
    if (next.mask <= 0 || next.mask > ProcessPolicy.all) return false;
    if (old.mask == next.mask && old.priority == next.priority) return false;
    if (next.priority == .normal && next.mask == ProcessPolicy.all) {
      forget(process.pid);
    } else {
      _policies[process.pid] = next;
    }
    notifyListeners();
    return true;
  }

  bool stopWorker(ProcessInfo process) {
    if (process.locked || process.group != .background || !_stopped.add(process.pid)) return false;
    forget(process.pid);
    notifyListeners();
    return true;
  }

  /// 窗口和服务自身会发送退出通知，此处不重复触发重绘。
  void forget(int pid) => _policies.remove(pid);

  void reboot() {
    _pids.clear();
    _stopped.clear();
    _policies.clear();
    for (final service in TaskService.values) {
      if (startType(service) != .auto) {
        _pids[service] = null;
      } else if (service.initialPid == null) {
        _pids[service] = _allocate();
      }
    }
    notifyListeners();
  }
}
