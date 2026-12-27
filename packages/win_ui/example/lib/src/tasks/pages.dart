part of 'app.dart';

enum _Field {
  name('名称', 304),
  status('状态', 60),
  pid('PID', 72),
  cpu('CPU', 68),
  memory('内存', 95),
  disk('磁盘', 89),
  network('网络', 84),
  gpu('GPU', 73),
  engine('GPU 引擎', 128),
  power('电源使用情况', 100),
  trend('电源使用情况趋势', 124),
  user('用户名', 136),
  private('内存(活动的专用工作集)', 165),
  priority('基本优先级', 95),
  threads('线程', 73),
  handles('句柄', 78),
  command('命令行', 322),
  platform('平台', 68),
  affinity('处理器相关性', 125),
  description('描述', 257),
  publisher('发布者', 213),
  impact('启动影响', 116),
  cpuTime('CPU 时间', 110),
  transfer('网络', 121),
  metered('按流量计费的网络', 155),
  tiles('磁贴更新', 114),
  group('组', 218);

  const _Field(this.label, this.width);
  final String label;
  final double width;
  bool get meter => switch (this) {
    cpu || memory || disk || network || gpu => true,
    _ => false,
  };
  bool get number =>
      meter ||
      switch (this) {
        pid || private || cpuTime || transfer || metered || tiles || threads || handles => true,
        _ => false,
      };
}

enum _User { current }

/// 每页各自保留列宽、顺序与稳定选择，不把某一秒的行号保存为选区。
class _PageState {
  final widths = <_Field, double>{};
  _Field? sort;
  bool ascending = true;
  Object? selected;
}

/// 表格行只保存业务数据，不预创建单元格或命中节点。
class const _Line(
  final Object item,
  final String name, {
  final String? icon,
  final bool child = false,
  final Map<_Field, Object> values = const {},
  final Usage? use,
}) {
  Object get id => item is TaskRow ? (item as TaskRow).id : item;
  bool get heading => item is TaskGroup;
  bool get expandable => heading || item == _User.current || item is TaskRow && (item as TaskRow).application;

  Object value(_Field field) {
    if (field == .name) return name;
    final usage = use;
    if (usage == null) return values[field] ?? '';
    return switch (field) {
      .cpu => usage.cpu,
      .memory || .private => usage.memory,
      .disk => usage.disk,
      .network => usage.network,
      .gpu => usage.gpu,
      .power => usage.energy,
      .engine => usage.gpu > .01 ? 'GPU 0 - 3D' : '',
      _ => values[field] ?? '',
    };
  }
}

class const _Sheet(final List<_Field> fields, final List<_Line> lines) {
  _Line? byId(Object? id) => id == null ? null : lines.where((row) => row.id == id).firstOrNull;
}

extension _Pages on _TaskState {
  static const _processFields = <_Field>[
    .name,
    .pid,
    .status,
    .cpu,
    .memory,
    .disk,
    .network,
    .gpu,
    .engine,
    .power,
    .trend,
  ];
  static const _historyFields = <_Field>[.name, .cpuTime, .transfer, .metered, .tiles];
  static const _detailsFields = <_Field>[
    .name,
    .pid,
    .status,
    .user,
    .cpu,
    .disk,
    .network,
    .gpu,
    .private,
    .priority,
    .threads,
    .handles,
    .platform,
    .affinity,
    .engine,
    .command,
    .description,
  ];
  static const _defaultDetails = <_Field>{.name, .pid, .status, .user, .cpu, .private, .description};

  int _compare(_Line a, _Line b) {
    final field = view.sort;
    if (field == null) return 0;
    final x = a.value(field), y = b.value(field);
    final n = x is num && y is num ? x.compareTo(y) : x.toString().toLowerCase().compareTo(y.toString().toLowerCase());
    if (n != 0) return view.ascending ? n : -n;
    return a.id.toString().compareTo(b.id.toString());
  }

  void _sort(TableSort sort) {
    update(() {
      view.sort = sort.columnKey as _Field;
      view.ascending = sort.ascending;
      if (page == .processes) grouped = view.sort == .name;
    });
    if (view.selected case final id?) _reveal(id);
  }

  _Line _process(TaskRow row) {
    final p = row.first;
    return _Line(
      row,
      row.name,
      icon: p.icon,
      child: row.child,
      use: row.usage,
      values: {
        .pid: p.pid,
        .status: row.suspended ? '已挂起' : '',
        .trend: row.usage.energy > 11
            ? '中'
            : row.usage.energy > 3
            ? '低'
            : '非常低',
      },
    );
  }

  _Sheet _processes() {
    final roots = monitor.roots.map(_process).toList();
    final lines = <_Line>[];
    void section(List<_Line> children) {
      if (view.sort != null) children.sort(_compare);
      for (final line in children) {
        lines.add(line);
        final row = line.item as TaskRow;
        if (row.application && expanded.contains(row.id)) {
          for (final member in row.members) {
            lines.add(_process(TaskRow.single(member, child: true)));
          }
        }
      }
    }

    if (grouped) {
      for (final group in TaskGroup.values) {
        final items = roots.where((line) => (line.item as TaskRow).group == group).toList();
        if (items.isEmpty) continue;
        lines.add(_Line(group, '${group.label} (${items.length})'));
        if (!folded.contains(group)) section(items);
      }
    } else {
      section(roots);
    }
    return _Sheet([
      for (final field in _processFields)
        if (!hidden.contains(field)) field,
    ], lines);
  }

  _Sheet _project() {
    if (page == .processes) return _processes();
    final prefs = session.prefs;
    final columns = <_Field>[];
    final lines = <_Line>[];
    switch (page) {
      case .processes || .performance:
        throw StateError('当前页不是独立数据表');
      case .history:
        columns.addAll(_historyFields);
        for (final app in DeskApp.values.where((app) => app.shownInStart)) {
          final elapsed = session.appDuration(app).inSeconds;
          final count = session.launches[app] ?? 0;
          final internet = app == .edge;
          final traffic = session.device.wlan.usage(app);
          lines.add(
            _Line(
              app,
              app.title,
              icon: app.asset,
              values: {
                .cpuTime: (elapsed * (internet ? .09 : .024) + count * .8).floor(),
                .transfer: traffic.bytes / (1024 * 1024),
                .metered: traffic.metered / (1024 * 1024),
                .tiles: prefs.pinnedStart.contains(app) ? count * .015 : 0,
              },
            ),
          );
        }
      case .startup:
        columns.addAll([.name, if (showPublisher) .publisher, .status, .impact]);
        for (final app in DeskApp.values.where((a) => a.shownInStart && prefs.installed(a))) {
          final active = prefs.startup.contains(app);
          lines.add(
            _Line(
              app,
              app.title,
              icon: app.asset,
              values: {
                .publisher: app == .projects ? '工作区示例' : 'Microsoft Corporation',
                .status: active ? '已启用' : '已禁用',
                .impact: !active
                    ? '无'
                    : switch (app) {
                        .edge => '高',
                        .photos || .explorer || .settings => '中',
                        _ => '低',
                      },
              },
            ),
          );
        }
      case .users:
        columns.addAll([.name, .status, .cpu, .memory, .disk, .network, .gpu]);
        final owned = monitor.processes.where((p) => p.user).toList();
        lines.add(
          _Line(
            _User.current,
            '${prefs.user} (${owned.length})',
            icon: 'user',
            use: owned.fold<Usage>(const Usage(), (v, p) => v + p.usage),
          ),
        );
        if (expanded.contains(_User.current)) {
          final children = [for (final p in owned) _process(TaskRow.single(p, child: true))];
          if (view.sort != null) children.sort(_compare);
          lines.addAll(children);
        }
      case .details:
        columns.addAll(_detailsFields.where((field) => detailFields.contains(field) || extraResource == field));
        for (final info in monitor.processes) {
          final policy = monitor.system.policy(info.pid);
          lines.add(
            _Line(
              TaskRow.single(info),
              info.executable,
              icon: info.icon,
              use: info.usage,
              values: {
                .pid: info.pid,
                .status: info.status,
                .user: info.user ? prefs.user : 'SYSTEM',
                if (detailFields.contains(_Field.priority))
                  .priority: TaskPriority.values.length - policy.priority.index,
                if (detailFields.contains(_Field.threads)) .threads: info.threads,
                if (detailFields.contains(_Field.handles)) .handles: info.handles,
                if (detailFields.contains(_Field.platform)) .platform: '64 位',
                if (detailFields.contains(_Field.affinity)) .affinity: policy.processors,
                if (detailFields.contains(_Field.command)) .command: info.service?.command ?? info.executable,
                .description: info.name,
              },
            ),
          );
        }
        if (view.sort == null) lines.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case .services:
        columns.addAll([.name, .pid, .description, .status, .group]);
        for (final service in TaskService.values) {
          final pid = monitor.pidFor(service);
          lines.add(
            _Line(
              service,
              service.code,
              icon: 'control_panel',
              values: {
                .pid: ?pid,
                .description: service.title,
                .status: pid == null ? '已停止' : '正在运行',
                .group: service.group,
              },
            ),
          );
        }
        if (view.sort == null) lines.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    if (view.sort != null && page != .users) lines.sort(_compare);
    return _Sheet(columns, lines);
  }

  double _width(_Field field) => switch ((page, field)) {
    (.details, .name) => 193,
    (.services, .name) => 168,
    (.startup, .name) => 251,
    (.history, .name) => 218,
    (.details, .status) || (.services, .status) || (.startup, .status) => 104,
    (.services, .description) => 317,
    _ => field.width,
  };

  String _fieldName(_Field field) => switch ((page, field)) {
    (.users, .name) => '用户',
    _ => field.label,
  };

  String _total(_Field field) {
    final data = monitor.latest;
    final value = switch (field) {
      .cpu => data.cpu,
      .memory => data.memory / TaskMonitor.usable * 100,
      .disk => math.max(data.systemDisk, data.dataDisk),
      .network => (data.received + data.sent) / TaskMonitor.linkSpeed * 100,
      .gpu => data.gpu,
      _ => null,
    };
    return value == null ? '' : '${value.round()}%';
  }

  static String _decimal(double value) => value < .05 ? '0' : value.toStringAsFixed(1);

  String _text(_Line line, _Field field) {
    final value = line.value(field);
    if (value is! num) return value.toString();
    final v = value.toDouble();
    String ratio(double max) => '${_decimal(v * 100 / max)}%';
    return switch (field) {
      .cpu when page == .details => v.round().toString().padLeft(2, '0'),
      .cpu || .gpu => '${_decimal(v)}%',
      .disk => percent.contains(field) ? ratio(120) : '${_decimal(v)} MB/秒',
      .network => percent.contains(field) ? ratio(TaskMonitor.linkSpeed) : '${_decimal(v)} Mbps',
      .memory => percent.contains(field) ? ratio(TaskMonitor.usable) : '${_decimal(v)} MB',
      .private => '${_number((v * 1024).round())} K',
      .priority => TaskPriority.values[TaskPriority.values.length - value.toInt()].title,
      .power => line.use!.power,
      .cpuTime => TaskMonitor.duration(Duration(seconds: value.toInt())),
      .metered || .tiles || .transfer => '${v.toStringAsFixed(1)} MB',
      _ => value.toString(),
    };
  }

  static String _number(int n) {
    final raw = n.toString();
    return [for (int i = 0; i < raw.length; i++) '${i > 0 && (raw.length - i) % 3 == 0 ? "," : ""}${raw[i]}'].join();
  }

  /// 表格按实际读数插值；选中行由表格自身绘制，不被热力色遮住。
  Color? _heat(_Line line, _Field field) {
    if (line.heading || view.selected == line.id) return null;
    if (page != .processes && page != .users && page != .history) return null;
    final history = page == .history;
    final value = line.value(field);
    final max = switch (field) {
      .cpu || .gpu => 20.0,
      .memory => 4096.0,
      .disk => 7.0,
      .network => 20.0,
      .power => 22.0,
      .trend => 1.0,
      .cpuTime => 35.0,
      .metered || .transfer || .tiles => 12.0,
      _ => null,
    };
    if (max == null) return null;
    final intensity = field == .power || field == .trend
        ? switch (field == .power ? line.use?.power : value) {
            '非常高' => 1.0,
            '高' => .82,
            '中' => .50,
            '低' => .18,
            _ => 0.0,
          }
        : value is num
        ? (value / max).clamp(0.0, 1.0)
        : 0.0;
    final pale = Color(history ? (dark ? 0xff213c4e : 0xffdef2ff) : (dark ? 0xff4b452c : 0xfffff4c1));
    final bright = Color(history ? (dark ? 0xff365d7e : 0xff57afe5) : (dark ? 0xff89552e : 0xffff9e20));
    if (!history && !dark && intensity > .85 && field == .power) return const Color(0xfffa6828);
    return Color.lerp(pale, bright, intensity);
  }
}
