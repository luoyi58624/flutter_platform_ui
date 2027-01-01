part of 'tasks.dart';

/// 所有进程动作捕获打开菜单时的进程身份。采样重新排序、同名进程和 PID
/// 复用都不能把已确认的请求转发给另一行。
extension _TaskActions on _TasksState {
  bool _live(ProcessKey key) => interactive && monitor.frame?.processes.any((p) => p.process.key == key) == true;

  Future<void> _taskAction(ProcessReading row, TaskAction action) => command('任务管理器', (api) async {
    final task = row.process;
    if (!task.manageable || task.key.start == null) return;
    if (action == .end) {
      final yes = await WinDialog.confirm(
        context,
        title: '结束任务',
        message:
            '确定要强制结束本机进程“${task.name}”（PID ${task.key.pid}）吗？\n\n'
            '所有未保存的数据都将丢失。${task.hasWindow ? '如果只想退出程序，可以先选择“关闭窗口”。' : ''}',
        accept: '结束任务',
        destructive: true,
        icon: const WinIcon(.warning, size: 32, color: .new(0xffd68b00)),
      );
      if (!yes) return;
    }
    if (!_live(task.key)) throw const MachineProblem('原进程已退出，请重新选择。');
    try {
      await api.actOnTask(task.key, action);
    } finally {
      if (action != .switchTo) unawaited(monitor.refresh());
    }
  });

  Future<void> _priority(ProcessReading row, TaskPriority level) => command('更改优先级', (api) async {
    final task = row.process;
    if (!task.manageable || task.key.start == null) return;
    final yes = await WinDialog.confirm(
      context,
      title: '更改优先级',
      message:
          '将本机进程“${task.name}”（PID ${task.key.pid}）的优先级更改为“${level.label}”？'
          '\n\n这可能会影响其他应用的响应速度。',
      accept: '更改优先级',
      destructive: true,
    );
    if (!yes) return;
    if (!_live(task.key)) throw const MachineProblem('原进程已退出，请重新选择。');
    await api.setPriority(task.key, level);
  });

  Future<void> _reveal(ProcessReading row) => command('打开文件所在的位置', (api) async {
    final info = await api.taskInfo(row.process.key);
    if (LocalPath.parse(info.path) == null || LocalPath.parent(info.path) == null) {
      throw const MachineProblem('此进程的映像不在可浏览的本地目录中。');
    }
    if (interactive) session.launch(.explorer, page: info.path, newWindow: true);
  });

  Future<void> _inspect(ProcessReading row) => command('进程属性', (api) async {
    final p = row.process;
    TaskInfo? info;
    if (p.key.start != null) {
      try {
        info = await api.taskInfo(p.key);
      } on MachineProblem {
        // 进程消失或权限不足时仍能查看已经取得的快照。
      }
    }
    if (!mounted || !interactive) return;
    await WinMessageBox.show(
      context,
      title: '${p.name} 属性',
      message:
          '映像路径：${info?.path ?? '不可用'}\n'
          'PID：${p.key.pid}      父 PID：${p.parentPid ?? '—'}\n'
          '会话 ID：${p.sessionId ?? '—'}      优先级：${info?.priority?.label ?? '—'}\n'
          '启动时间：${_Field.started.text(row)}\n'
          '线程：${p.threads}      句柄：${p.handles ?? '—'}\n'
          'CPU：${_Field.cpu.text(row)}      工作集：${_Field.memory.text(row)}\n'
          'I/O 读取：${_Field.read.text(row)}      写入：${_Field.write.text(row)}\n\n'
          'I/O 包含文件、网络及其他设备传输。— 表示暂无可用读数。',
    );
  });

  Future<void> _runTask() => command('创建新任务', (api) async {
    final program = await WinDialog.show<String>(context, width: 465, builder: (context) => _NewTask(api: api));
    if (program == null || !interactive) return;
    await api.runTask(program);
    unawaited(monitor.refresh());
  });

  List<MenuItem> _taskMenu(ProcessReading item) {
    final p = item.process;
    final disabled = busy || !p.manageable || p.key.start == null;
    return [
      if (p.hasWindow) ...[
        .new(title: '切换至(S)', disabled: disabled, onPressed: () => _taskAction(item, .switchTo)),
        .new(title: '关闭窗口(C)', disabled: disabled, onPressed: () => _taskAction(item, .close)),
        const .divider(),
      ],
      .new(title: '结束任务(E)', disabled: disabled, onPressed: () => _taskAction(item, .end)),
      if (_tab == .processes)
        .new(
          title: '转到详细信息(D)',
          onPressed: () => _changeTab(.details, reveal: p.key),
        ),
      if (_tab == .details)
        .new(
          title: '设置优先级(P)',
          disabled: disabled,
          children: [
            for (final level in TaskPriority.values.reversed)
              .new(title: level.label, onPressed: () => _priority(item, level)),
          ],
        ),
      const .divider(),
      .new(title: '打开文件所在的位置(O)', disabled: busy || p.key.start == null, onPressed: () => _reveal(item)),
    ];
  }

  Widget _taskBar(String caption) {
    final row = _current;
    final enabled =
        !busy && monitor.error == null && row != null && row.process.manageable && row.process.key.start != null;
    return Div(
      style: .new(
        padding: const .symmetric(horizontal: 9, vertical: 8),
        options: WinComponents.nativeLines,
        border: .only(borderTop: .new(borderColor: edge)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            if (box.maxWidth > 490)
              Expanded(
                child: Text(
                  busy ? '正在处理…' : caption,
                  style: .new(
                    color: monitor.error == null ? ink : link,
                    fontSize: 13,
                    maxLines: 1,
                    textOverflow: .ellipsis,
                  ),
                ),
              ),
            Flexible(
              child: Input(
                key: ValueKey('host-task-filter-${_tab.name}'),
                focusNode: _filterFocus,
                placeholder: '名称或 PID',
                themeData: WinInputThemeData(clearable: true),
                onChanged: _filterTasks,
                style: const .new(height: 26, fontSize: 13),
              ),
            ),
            const SizedBox(width: 12),
            Button(
              key: const ValueKey('host-end-task'),
              disabled: !enabled,
              onTap: (_) {
                if (enabled) unawaited(_taskAction(row, .end));
              },
              child: '结束任务(E)',
            ),
          ],
        ),
      ),
    );
  }
}

/// 选择文件并不会自动启动；只有对话框中显式提交才调用 Windows。
class const _NewTask({required final MachineControl api}) extends StatefulWidget {
  @override
  State<_NewTask> createState() => _NewTaskState();
}

class _NewTaskState extends State<_NewTask> {
  String _value = '';
  String? _error;
  bool _browsing = false;

  Future<void> _browse() async {
    if (_browsing) return;
    setState(() => _browsing = true);
    try {
      final path = await widget.api.browseTask();
      if (path != null && mounted) {
        _value = path;
        _error = null;
      }
    } on MachineProblem catch (problem) {
      _error = problem.message;
    } finally {
      if (mounted) setState(() => _browsing = false);
    }
  }

  void _submit() {
    if (_browsing) return;
    final program = _value.trim();
    if (program.isEmpty) {
      setState(() => _error = '请输入要打开的本机程序或文件。');
    } else {
      Navigator.pop(context, program);
    }
  }

  @override
  Widget build(BuildContext context) => WinDialog(
    title: '创建新任务',
    actions: [
      Button(key: const ValueKey('host-start-task'), disabled: _browsing, onTap: (_) => _submit(), child: '确定'),
      Button(onTap: (_) => Navigator.pop(context), child: '取消'),
      Button(key: const ValueKey('host-browse-task'), disabled: _browsing, onTap: (_) => _browse(), child: '浏览(B)…'),
    ],
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        const Row(
          children: [
            WinIcon(.apps, size: 32, color: .new(0xff0078d4)),
            SizedBox(width: 12),
            Expanded(child: Text('输入系统程序名或本地文件的完整路径。确定后将在本机打开，不解析命令行参数。')),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            const Text('打开(O)：'),
            const SizedBox(width: 8),
            Expanded(
              child: Input(
                key: const ValueKey('host-program'),
                autofocus: true,
                value: _value,
                themeData: WinInputThemeData(error: _error != null),
                onChanged: (value) {
                  _value = value;
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
        if (_error case final text?) Text(text, style: const .new(color: .new(0xffc42b1c))),
      ],
    ),
  );
}
