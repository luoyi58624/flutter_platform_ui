part of 'tasks.dart';

enum _Field {
  name('名称', 235),
  pid('PID', 67),
  threads('线程', 64),
  cpu('CPU', 72),
  memory('内存(工作集)', 117),
  read('I/O 读取', 109),
  write('I/O 写入', 109),
  parent('父 PID', 82),
  session('会话 ID', 84),
  handles('句柄', 76),
  started('启动时间', 172);

  static const processes = <_Field>[.name, .pid, .threads, .cpu, .memory, .read, .write];
  static const details = <_Field>[
    .name,
    .pid,
    .parent,
    .session,
    .cpu,
    .memory,
    .threads,
    .handles,
    .started,
    .read,
    .write,
  ];

  const _Field(this.label, this.width);
  final String label;
  final double width;

  num? value(ProcessReading row) => switch (this) {
    .pid => row.process.key.pid,
    .threads => row.process.threads,
    .cpu => row.cpu,
    .memory => row.process.workingSet,
    .read => row.read,
    .write => row.write,
    .parent => row.process.parentPid,
    .session => row.process.sessionId,
    .handles => row.process.handles,
    .started => row.process.key.start,
    .name => null,
  };

  String text(ProcessReading row) => switch (this) {
    .name => row.process.name,
    .cpu => row.cpu == null ? '—' : '${row.cpu!.toStringAsFixed(1)}%',
    .memory => row.process.workingSet == null ? '—' : '${(row.process.workingSet! / 1048576).toStringAsFixed(1)} MB',
    .read => HostFormat.rate(row.read),
    .write => HostFormat.rate(row.write),
    .started => row.process.key.start == null ? '—' : HostFormat.started(row.process.key.start!),
    _ => value(row)?.toString() ?? '—',
  };
}

class const _Processes({
  super.key,
  required final _TasksState owner,
  required final HostFrame frame,
  required final bool group,
  required final bool details,
  required final String filter,
  required final bool active,
  required final double width,
  required final double scale,
}) extends StatefulWidget {
  @override
  State<_Processes> createState() => _ProcessesState();
}

class _ProcessesState extends State<_Processes> {
  _TasksState get owner => widget.owner;
  final _collapsed = <bool>{};
  final _icons = <int, Future<Uint8List?>>{};
  final _popup = GlobalKey<PopupState>();
  final _focus = FocusNode(debugLabel: '本机进程表');
  List<_Field> get _fields => widget.details ? _Field.details : _Field.processes;
  late final _table = TableController(
    rowKey: 'id',
    localSort: false,
    sortRequired: true,
    focusNode: _focus,
    headerCellBuilder: _header,
  );
  _Field _order = .name;
  bool _ascending = true;
  ProcessKey? get _selected => owner._selected;
  ProcessReading? get _current => owner._current;

  @override
  void initState() {
    super.initState();
    _sync(columns: true);
    if (_selected case final key?) unawaited(_table.scrollTo(key));
  }

  @override
  void didUpdateWidget(_Processes previous) {
    super.didUpdateWidget(previous);
    final columns = previous.scale != widget.scale || previous.width != widget.width;
    if (columns ||
        previous.frame != widget.frame ||
        previous.group != widget.group ||
        previous.filter != widget.filter) {
      _sync(columns: columns);
    }
  }

  @override
  void dispose() {
    _table.dispose();
    _focus.dispose();
    super.dispose();
  }

  int _compare(ProcessReading a, ProcessReading b) {
    if (widget.group && a.process.hasWindow != b.process.hasWindow) return a.process.hasWindow ? -1 : 1;
    final int order;
    if (_order == .name) {
      order = a.process.name.toLowerCase().compareTo(b.process.name.toLowerCase());
    } else {
      final left = _order.value(a);
      final right = _order.value(b);
      if (left == null && right != null) return 1;
      if (left != null && right == null) return -1;
      order = left == null || right == null ? 0 : left.compareTo(right);
    }
    if (order != 0) return _ascending ? order : -order;
    return a.process.key.pid.compareTo(b.process.key.pid);
  }

  /// 排序和选区跟随 PID + 创建时间，而不是每次刷新的临时行对象。
  void _sync({bool columns = false}) {
    final filter = widget.filter;
    final ordered =
        widget.frame.processes
            .where(
              (row) =>
                  filter.isEmpty ||
                  row.process.name.toLowerCase().contains(filter) ||
                  row.process.key.pid.toString().contains(filter),
            )
            .toList()
          ..sort(_compare);
    if (_icons.isNotEmpty) {
      final live = {for (final row in ordered) ?row.process.iconToken};
      _icons.removeWhere((key, _) => !live.contains(key));
    }
    final rows = <Map<String, Object?>>[];
    final apps = ordered.where((row) => row.process.hasWindow).length;
    bool? prior;
    for (final row in ordered) {
      final app = row.process.hasWindow;
      if (widget.group) {
        if (prior != app) {
          rows.add({'id': app, 'count': app ? apps : ordered.length - apps});
          prior = app;
        }
        if (_collapsed.contains(app)) continue;
      }
      rows.add({'id': row.process.key, 'item': row});
    }
    _table.update(columns: columns ? _fields.map(_column) : null, data: rows);
    if (_table.sortState?.columnKey != _order || _table.sortState?.ascending != _ascending) {
      _table.sort(_order, ascending: _ascending);
    }
    final selected = _selected != null && rows.any((row) => row['id'] == _selected) ? _selected : null;
    _table.currentRowKey = selected;
    _table.selectedRowKeys = [?selected];
  }

  void _choose(Object id) {
    if (id is! ProcessKey) return;
    owner._choose(id);
    _table.currentRowKey = id;
    _table.selectedRowKeys = [id];
  }

  Widget _header(BuildContext context, TableHeaderCellScope scope) {
    final field = scope.header.columnKey as _Field;
    final right = field != .name;
    final total = !widget.details && (field == .cpu || field == .memory);
    return WinDetailsHeader(
      key: ValueKey('host-field-${field.name}'),
      scope: scope,
      alignEnd: right,
      indicatorAlignment: right ? .topLeft : .topCenter,
      background: scope.sorted ? .new(owner.dark ? 0xff384754 : 0xffe5f3ff) : null,
      child: Column(
        crossAxisAlignment: right ? .end : .start,
        mainAxisAlignment: total ? .spaceBetween : .end,
        children: [
          if (total)
            Flexible(
              child: ListenableBuilder(
                listenable: owner.monitor,
                builder: (_, _) {
                  final usage = owner.monitor.frame!.usage;
                  return FittedBox(
                    fit: .scaleDown,
                    child: Text(
                      HostFormat.percent(field == .cpu ? usage.cpu : usage.ram),
                      style: .new(fontSize: 18, lineHeight: 1.14, color: owner.ink),
                    ),
                  );
                },
              ),
            ),
          Padding(
            padding: const .only(bottom: 4),
            child: Text(
              field.label,
              style: .new(
                fontSize: 13,
                lineHeight: 1.14,
                maxLines: 1,
                textOverflow: .ellipsis,
                color: .new(owner.dark ? 0xffdddddd : 0xff3f5469),
              ),
            ),
          ),
        ],
      ),
    );
  }

  TableColumn _column(_Field field) {
    final other = _fields.skip(1).fold(0.0, (sum, f) => sum + f.width) * widget.scale;
    return .new(
      key: field,
      title: field.label,
      sort: true,
      initialSortAscending: field == .name || field == .pid,
      width: field == .name
          ? math.max(field.width * widget.scale, widget.width - other - 18)
          : field.width * widget.scale,
      minWidth: field == .name ? 128 : 52,
      align: field == .name ? .left : .right,
      slotBuilder: (context, cell) {
        final item = cell.row['item'] as ProcessReading?;
        if (item != null) return _cell(field, item);
        if (field != .name) return const SizedBox.shrink();
        final app = cell.rowKey as bool;
        return Row(
          children: [
            const SizedBox(width: 7),
            WinIcon(_collapsed.contains(app) ? .right : .down, size: 12, color: owner.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${app ? "应用" : "后台进程"} (${cell.row['count']})',
                style: .new(fontSize: 16, color: owner.link, maxLines: 1, textOverflow: .ellipsis),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 仅有数值的指标参与热力着色；缺少权限的列不暗示读数为 0。
  Color? _heat(_Field field, ProcessReading item) {
    final value = field.value(item);
    if (value == null) return null;
    final double intensity;
    switch (field) {
      case .cpu:
        intensity = value / 35;
      case .memory:
        intensity = value / math.max(1, widget.frame.sample.totalRam * .12);
      case .read || .write:
        intensity = value / (20 * 1024 * 1024);
      default:
        return null;
    }
    return .lerp(
      .new(owner.dark ? 0xff463c24 : 0xfffff4c0),
      .new(owner.dark ? 0xff895629 : 0xffffb350),
      intensity.clamp(0, 1),
    );
  }

  /// 仅挂载的应用行需要图标；每秒更新进程表不重复提取、传输或解码 PNG。
  Widget _icon(ProcessSample process) {
    final token = process.iconToken;
    final fallback = WinIcon(
      process.hasWindow ? .apps : .settings,
      size: 15,
      color: .new(owner.dark ? 0xff93cfff : 0xff49789d),
    );
    if (token == null) return fallback;
    return FutureBuilder<Uint8List?>(
      key: ValueKey(token),
      future: _icons[token] ??= owner.monitor.source.windowIcon(token),
      builder: (_, snapshot) {
        final bytes = snapshot.data;
        return bytes == null
            ? fallback
            : SizedBox.square(
                dimension: 16,
                child: Image.memory(bytes, fit: .contain, filterQuality: .medium),
              );
      },
    );
  }

  Widget _cell(_Field field, ProcessReading item) {
    final heat = widget.details ? null : _heat(field, item);
    final name = field == .name;
    final text = Text(
      field.text(item),
      style: .new(
        color: owner.ink,
        fontSize: 13,
        lineHeight: 1.25,
        fontFeatureSettings: name ? null : const [FontFeature.tabularFigures()],
        maxLines: 1,
        textOverflow: .ellipsis,
      ),
    );
    return TaskMetricCell(
      heat: heat,
      border: heat == null ? .new(owner.dark ? 0xff404040 : 0xffefefef) : .new(owner.dark ? 0xff595139 : 0xfff3e5aa),
      padding: .only(left: name && widget.group ? 26 : 8, right: 8),
      alignment: name ? .centerLeft : .centerRight,
      child: name
          ? Row(
              key: ValueKey('host-pid-${item.process.key.pid}'),
              children: [
                _icon(item.process),
                const SizedBox(width: 7),
                Expanded(child: text),
              ],
            )
          : text,
    );
  }

  void _properties(ProcessReading item) {
    if (owner.control != null) {
      unawaited(owner._inspect(item));
      return;
    }
    final p = item.process;
    WinMessageBox.show(
      context,
      title: '${p.name} 属性',
      message:
          'PID：${p.key.pid}\n线程：${p.threads}\nCPU：${_Field.cpu.text(item)}\n'
          '工作集：${_Field.memory.text(item)}\nI/O 读取：${_Field.read.text(item)}\nI/O 写入：${_Field.write.text(item)}\n\n'
          'I/O 包含文件、网络及其他设备传输。— 表示暂无可用读数。',
    );
  }

  @override
  Widget build(BuildContext context) => ContextMenu(
    triggers: const {.longPress},
    popupKey: _popup,
    getMenus: () => [
      if (_current case final item?) ...[
        if (owner.control != null) ...owner._taskMenu(item),
        .new(title: '属性(R)', onPressed: () => _properties(item)),
      ],
      .new(title: '立即刷新(R)', onPressed: owner.monitor.refresh),
    ],
    child: Div(
      style: .new(
        vars: {
          Tokens.table: WinTableThemeData(
            active: widget.active,
            styleBuilder: (skin) => TaskMetricCell.rowHighlights(skin).copyWith(
              rowHeight: widget.details ? 23 : math.max(29.0, widget.scale * 20 + 6),
              headerHeight: widget.details ? 29 : math.max(46.0, widget.scale * 38 + 8),
              cellPadding: EdgeInsets.zero,
              highlightCurrentRow: false,
            ),
          ),
        },
      ),
      child: Table(
        controller: _table,
        event: .new(
          onSort: (sort) {
            _order = sort.columnKey as _Field;
            _ascending = sort.ascending;
            _sync();
          },
          onCurrentChanged: (row) {
            if (row?['id'] case final id?) _choose(id);
          },
          onRowTap: (row) {
            _focus.requestFocus();
            if (row.rowKey case final bool app) {
              if (!_collapsed.remove(app)) _collapsed.add(app);
              if (_current?.process.hasWindow == app && _collapsed.contains(app)) owner._choose(null);
              _sync();
            } else {
              _choose(row.rowKey);
            }
          },
          onRowDoubleTap: (row) {
            if (row.row['item'] case final ProcessReading item) {
              if (owner.control != null && item.process.hasWindow && item.process.manageable && !widget.details) {
                unawaited(owner._taskAction(item, .switchTo));
              } else {
                _properties(item);
              }
            }
          },
          onRowSecondaryTap: (row, pos) {
            if (row.rowKey is! ProcessKey) return;
            _focus.requestFocus();
            _choose(row.rowKey);
            _popup.currentState?.open(position: pos);
          },
        ),
      ),
    ),
  );
}
