import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent;
import 'package:win_example/src/ui.dart';

import '../desktop/session.dart';
import '../tasks/metric_cell.dart';
import 'control.dart';
import 'machine.dart';
import 'monitor.dart';
import 'window.dart';

part 'processes.dart';
part 'performance.dart';
part 'task_actions.dart';

enum _Tab {
  processes('进程'),
  performance('性能'),
  details('详细信息');

  const _Tab(this.label);
  final String label;
}

/// 用真实进程与资源快照构建任务管理器。绝不把本机 PID 交给模拟进程命令。
class const HostTasks({super.key, required final AppInstance instance}) extends StatefulWidget {
  static WindowContent open(AppInstance instance) => .new(
    title: instance.machine is MachineControl ? '任务管理器 · 本机' : '任务管理器 · 本机（只读）',
    child: HostTasks(instance: instance),
  );

  @override
  State<HostTasks> createState() => _TasksState();
}

class _TasksState extends HostWindowState<HostTasks> {
  @override
  MachineSource get source => widget.instance.machine!;
  late final monitor = HostMonitor(source);
  _Tab _tab = .processes;
  bool get _performance => _tab == .performance;
  final _filterFocus = FocusNode(debugLabel: '本机进程筛选');
  String _query = '';
  ProcessKey? _selected;
  ProcessReading? get _current =>
      _selected == null ? null : monitor.frame?.processes.where((p) => p.process.key == _selected).firstOrNull;
  bool _group = true;
  _Resource _resource = .cpu;
  MenuBar? _menu;
  Record? _menuState;

  @override
  void initState() {
    super.initState();
    widget.instance.route.addListener(_route);
    _readRoute();
  }

  void _readRoute() {
    final page = widget.instance.route.value;
    final resource = _Resource.values.where((r) => r.name == page).firstOrNull;
    _tab = page == 'performance' || resource != null
        ? .performance
        : page == 'details'
        ? .details
        : .processes;
    if (resource != null) _resource = resource;
  }

  void _route() => setState(_readRoute);

  void _choose(ProcessKey? key) {
    if (_selected != key) setState(() => _selected = key);
  }

  void _filterTasks(String value) {
    final query = value.trim().toLowerCase();
    if (_query == query) return;
    setState(() {
      _query = query;
      _selected = null;
    });
  }

  void _changeTab(_Tab value, {ProcessKey? reveal}) {
    setState(() {
      _tab = value;
      _selected = reveal;
      _query = '';
    });
  }

  @override
  void visibilityChanged(bool shown) => monitor.setVisible(shown);

  @override
  void dispose() {
    widget.instance.route.removeListener(_route);
    _filterFocus.dispose();
    monitor.dispose();
    super.dispose();
  }

  /// 采样不重建菜单项，以免刷新时丢失展开菜单、助记键和焦点。
  Widget _commands() {
    final state = (window.active, window.alwaysOnTop, _group, monitor.paused, busy, _tab);
    if (_menuState != state) {
      _menuState = state;
      _menu = MenuBar(
        style: .new(vars: {Tokens.menuBarItem: WinMenuBarThemeData(globalShortcuts: window.active && !busy)}),
        items: [
          .new(
            title: '文件(F)',
            children: [
              if (control != null) ...[.new(title: '运行新任务(N)', disabled: busy, onPressed: _runTask), const .divider()],
              .new(title: '退出(X)', onPressed: window.close),
            ],
          ),
          .new(
            title: '选项(O)',
            children: [
              .new(
                title: '置于顶层(A)',
                selected: window.alwaysOnTop,
                onPressed: () => window.alwaysOnTop = !window.alwaysOnTop,
              ),
            ],
          ),
          .new(
            title: '查看(V)',
            children: [
              .new(title: '立即刷新(R)', shortcut: const .new(.f5), onPressed: monitor.refresh),
              .new(title: '暂停更新(P)', selected: monitor.paused, onPressed: monitor.togglePause),
              if (_tab == .processes) ...[
                const .divider(),
                .new(title: '按类型分组(G)', selected: _group, onPressed: () => setState(() => _group = !_group)),
              ],
            ],
          ),
        ],
      );
    }
    return _menu!;
  }

  Widget _status(HostFrame? frame) {
    final caption =
        monitor.error ??
        (monitor.paused
            ? '已暂停'
            : frame == null
            ? '正在读取…'
            : '进程: ${frame.processes.length}');
    if (control != null && !_performance) return _taskBar(caption);
    return WinStatusBar(
      message: Text(caption, style: const .new(fontSize: 12, maxLines: 1, textOverflow: .ellipsis)),
      parts: [
        if (control == null) const .new(86, Text('本机 · 只读')),
        if (frame != null) ...[
          .new(91, Text('CPU: ${HostFormat.percent(frame.usage.cpu)}')),
          .new(100, Text('内存: ${HostFormat.percent(frame.usage.ram)}')),
        ],
      ],
    );
  }

  Widget _body(BoxConstraints box) {
    final frame = monitor.frame;
    if (frame == null) {
      return Center(
        child: monitor.error == null ? const Text('正在读取进程…') : WinHyperlink('重新读取进程', onPressed: monitor.refresh),
      );
    }
    if (_performance) {
      return _Performance(
        owner: this,
        frame: frame,
        resource: _resource,
        onChanged: (value) => setState(() => _resource = value),
      );
    }
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    return _Processes(
      key: ValueKey(_tab),
      owner: this,
      frame: frame,
      group: _group && _tab == .processes,
      details: _tab == .details,
      filter: _query,
      active: window.active,
      width: box.maxWidth,
      scale: scale,
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent || !interactive || busy || control == null || _performance) return .ignored;
      if (HardwareKeyboard.instance.isControlPressed && event.logicalKey == .keyF) {
        _filterFocus.requestFocus();
      } else if (event.logicalKey == .delete && !_filterFocus.hasFocus) {
        final task = _current;
        if (task == null || !task.process.manageable) return .ignored;
        unawaited(_taskAction(task, .end));
      } else {
        return .ignored;
      }
      return .handled;
    },
    child: Div(
      style: .new(bgColor: paper, color: ink),
      child: LayoutBuilder(
        builder: (context, box) => ListenableBuilder(
          listenable: monitor,
          builder: (context, _) => Column(
            crossAxisAlignment: .stretch,
            children: [
              if (box.maxHeight > 165) _commands(),
              Tabs<_Tab>(
                value: _tab,
                onChanged: (next) => _changeTab(next!),
                tabs: [
                  for (final page in _Tab.values)
                    .new(
                      value: page,
                      label: Padding(
                        padding: const .symmetric(horizontal: 4),
                        child: Text(
                          page.label,
                          key: ValueKey('host-${page.name}'),
                          style: .new(color: ink, fontSize: 13, lineHeight: 1.25),
                        ),
                      ),
                    ),
                ],
              ),
              if (_tab == .processes && box.maxHeight >= 270) const SizedBox(height: 12),
              Expanded(child: _body(box)),
              _status(monitor.frame),
            ],
          ),
        ),
      ),
    ),
  );
}
