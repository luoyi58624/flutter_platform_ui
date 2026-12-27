part of 'app.dart';

/// 命令栏、快捷键、行右键和页脚共享同一组动作，所有句柄仅属于本桌面会话。
extension _TaskCommands on _TaskState {
  void _newTask() => session.launch(.run, page: 'new-task');

  /// 采样只改表格和曲线，不替换正在展开的命令列表。各页只比较会影响菜单的选项。
  WinMenuBar _commands(bool active) {
    final options = switch (page) {
      .processes => (grouped, hidden.fold<int>(0, (mask, field) => mask | (1 << field.index))),
      .performance => (summary, showGraphs, resource, logicalCores, kernelTime),
      .startup => showPublisher,
      _ => null,
    };
    final state = (window, active, window.alwaysOnTop, minimizeOnSwitch, rate, page, options);
    if (_menuState != state) {
      _menuBar = WinMenuBar(globalShortcuts: active, items: _menus());
      _menuState = state;
    }
    return _menuBar;
  }

  List<MenuItem> _menus() => [
    MenuItem(
      title: '文件(F)',
      children: [
        MenuItem(title: '运行新任务(N)', onPressed: _newTask),
        const MenuItem.divider(),
        MenuItem(title: '退出(X)', onPressed: window.close),
      ],
    ),
    MenuItem(
      title: '选项(O)',
      children: [
        MenuItem(
          title: '置于顶层(A)',
          selected: window.alwaysOnTop,
          onPressed: () => window.alwaysOnTop = !window.alwaysOnTop,
        ),
        MenuItem(
          title: '使用时最小化(M)',
          selected: minimizeOnSwitch,
          onPressed: () => update(() => minimizeOnSwitch = !minimizeOnSwitch),
        ),
        const MenuItem.divider(),
        MenuItem(
          title: '关于任务管理器',
          onPressed: () => WinDialog.alert(
            context,
            title: '关于任务管理器',
            message: '此处的应用来自示例桌面的窗口。后台进程、服务、硬件和资源使用量均为模拟数据。\n\n结束任务只会操作当前示例，不会读取或关闭电脑上的真实进程。',
          ),
        ),
      ],
    ),
    MenuItem(
      title: '查看(V)',
      children: [
        MenuItem(title: '立即刷新(R)', shortcut: const Shortcut(.f5), onPressed: () => monitor.sample(rate, manual: true)),
        MenuItem(
          title: '更新速度(U)',
          children: [
            for (final choice in Rate.values)
              ShellMenu.choice(title: choice.label, selected: rate == choice, onPressed: () => _setRate(choice)),
          ],
        ),
        const MenuItem.divider(),
        if (page == .processes) ...[
          MenuItem(title: '按类型分组(G)', selected: grouped, onPressed: () => update(() => grouped = !grouped)),
          MenuItem(title: '选择列', children: _columnMenu()),
        ],
        if (page == .processes || page == .users) ...[
          MenuItem(title: '全部展开(E)', onPressed: () => _expandAll(true)),
          MenuItem(title: '全部折叠(C)', onPressed: () => _expandAll(false)),
        ],
        if (page == .performance) ..._performanceMenu(),
        if (page == .startup)
          MenuItem(
            title: '显示发布者',
            selected: showPublisher,
            onPressed: () => update(() => showPublisher = !showPublisher),
          ),
        if (page == .history) MenuItem(title: '删除使用历史记录', onPressed: _clearHistory),
        if (page == .services) MenuItem(title: '打开详细信息', onPressed: () => _show(.details)),
        if (page == .details) ...[
          MenuItem(title: '选择列(S)', onPressed: _chooseDetails),
          MenuItem(
            title: '按 CPU 使用率排序',
            onPressed: () => update(() {
              detailFields.add(.cpu);
              view.sort = .cpu;
              view.ascending = false;
            }),
          ),
        ],
      ],
    ),
  ];

  List<MenuItem> _columnMenu() => [
    for (final field in _Pages._processFields)
      MenuItem(
        title: field.label,
        selected: !hidden.contains(field),
        disabled: field == .name,
        onPressed: () {
          if (field == .name) return;
          update(() {
            if (!hidden.add(field)) hidden.remove(field);
            if (view.sort == field && hidden.contains(field)) view.sort = null;
          });
        },
      ),
  ];

  List<MenuItem> _detailsMenu(_Field field) => [
    MenuItem(
      title: '隐藏列(H)',
      disabled: field == .name,
      onPressed: () {
        if (field == .name) return;
        update(() {
          detailFields.remove(field);
          if (extraResource == field) extraResource = null;
          if (view.sort == field) view.sort = null;
        });
      },
    ),
    MenuItem(title: '选择列(S)', onPressed: _chooseDetails),
  ];

  Future<void> _chooseDetails() async {
    final result = await WinDialog.show<Set<_Field>>(
      context,
      width: 342,
      builder: (_) => _ChooseColumns(initial: {...detailFields, ?extraResource}),
    );
    if (result == null || !mounted || window.closed) return;
    update(() {
      detailFields
        ..clear()
        ..addAll(result)
        ..add(.name);
      extraResource = null;
      final details = _views[TaskPage.details]!;
      if (!detailFields.contains(details.sort)) details.sort = null;
    });
  }

  List<MenuItem> _performanceMenu() => [
    MenuItem(title: '摘要视图(S)', selected: summary, onPressed: () => update(() => summary = !summary)),
    MenuItem(title: '显示图形(G)', selected: showGraphs, onPressed: () => update(() => showGraphs = !showGraphs)),
    if (resource == .cpu) ...[
      MenuItem(
        title: '将图形更改为',
        children: [
          ShellMenu.choice(
            title: '总体利用率',
            selected: !logicalCores,
            onPressed: () => update(() => logicalCores = false),
          ),
          ShellMenu.choice(title: '逻辑处理器', selected: logicalCores, onPressed: () => update(() => logicalCores = true)),
        ],
      ),
      MenuItem(title: '显示内核时间', selected: kernelTime, onPressed: () => update(() => kernelTime = !kernelTime)),
    ],
    MenuItem(title: '转到详细信息', onPressed: _resourceDetails),
    MenuItem(title: '打开资源监视器', onPressed: _openResources),
    MenuItem(title: '复制(C)', onPressed: _copyPerformance),
  ];

  void _openResources() => session.launch(.resources);

  Future<void> _copyPerformance() async {
    final sample = monitor.latest;
    await Clipboard.setData(
      ClipboardData(
        text: [
          '任务管理器 - 示例数据',
          'CPU\t${sample.cpu.round()}%',
          '内存\t${(sample.memory / 1024).toStringAsFixed(1)} / ${(TaskMonitor.usable / 1024).toStringAsFixed(1)} GB',
          '磁盘 0 (C:)\t${sample.systemDisk.round()}%',
          '磁盘 1 (D:)\t${sample.dataDisk.round()}%',
          'WLAN\t发送: ${TaskMonitor.networkSpeed(sample.sent)} 接收: ${TaskMonitor.networkSpeed(sample.received)}',
          'GPU 0\t${sample.gpu.round()}%',
        ].join('\r\n'),
      ),
    );
  }

  void _resourceDetails() {
    final state = _views[TaskPage.details]!;
    extraResource = switch (resource) {
      .gpu => .gpu,
      .systemDisk || .dataDisk => .disk,
      .network => .network,
      _ => null,
    };
    state.selected = null;
    state.sort = extraResource ?? (resource == .memory ? _Field.private : _Field.cpu);
    if (extraResource == null) detailFields.add(state.sort!);
    state.ascending = false;
    _show(.details);
  }

  void _switchTo(TaskRow task) {
    final target = task.window;
    if (target == null || target.closed) return;
    if (target != window && minimizeOnSwitch) window.minimize();
    target.activate();
  }

  void _activate(_Line line) {
    final item = line.item;
    if (line.expandable) {
      _toggle(line.id);
    } else if (item is TaskRow) {
      if (item.window != null) {
        _switchTo(item);
      } else {
        _properties(item);
      }
    } else if (item is TaskService) {
      _serviceInfo(item);
    } else if (item is DeskApp) {
      if (page == .startup) {
        _startup(item);
      } else {
        session.launch(item);
      }
    }
  }

  Future<void> _end(TaskRow task, {bool force = false}) async {
    if (task.locked) return;
    if (force) {
      final yes = await WinDialog.confirm(
        context,
        title: '任务管理器',
        message: '是否要结束“${task.first.executable}”？\n未保存的更改会丢失。此操作只影响示例桌面。',
        accept: '结束进程',
        destructive: true,
      );
      if (!yes || !mounted || window.closed) return;
    }
    monitor.end(task, force: force);
  }

  Entry? _image(TaskRow task) {
    final name = task.first.executable.toLowerCase();
    return session.files.system.descendants
        .where((f) => f.kind == .app && f.protected && f.name.toLowerCase() == name)
        .firstOrNull;
  }

  void _properties(TaskRow task) {
    final image = _image(task);
    final process = _ProcessProperties(monitor: monitor, task: task);
    if (image != null) {
      FileCommands.showProperties(context, session, [image], extra: (title: '进程', content: process));
      return;
    }
    WinDialog.show<bool>(
      context,
      width: 408,
      builder: (_) => WinPropertySheet(
        title: '${task.first.executable} 属性',
        icon: ShellIcon(task.first.icon, size: 16),
        tabs: [TabItem(value: 'process', label: const Text('进程'), child: process)],
      ),
    );
  }

  void _serviceInfo(TaskService service) {
    WinDialog.show<bool>(
      context,
      width: 444,
      builder: (_) => _ServiceProperties(system: monitor.system, service: service),
    );
  }

  Future<void> _priority(ProcessInfo process, TaskPriority value) async {
    if (process.locked || monitor.system.policy(process.pid).priority == value) return;
    final yes = await WinDialog.confirm(
      context,
      title: '任务管理器',
      message: '是否将“${process.executable}”的优先级更改为“${value.title}”？\n\n这只影响示例桌面中的 CPU 分配。',
      accept: '更改优先级',
      destructive: true,
    );
    if (yes && mounted && !window.closed) monitor.configure(process.pid, priority: value);
  }

  Future<void> _affinity(ProcessInfo process) async {
    if (process.locked) return;
    final initial = monitor.system.policy(process.pid).mask;
    final mask = await WinDialog.show<int>(
      context,
      width: 352,
      builder: (_) => _Affinity(executable: process.executable, initial: initial),
    );
    if (mask != null && mounted && !window.closed) monitor.configure(process.pid, mask: mask);
  }

  void _startup(DeskApp app) => session.prefs.update((p) {
    if (!p.startup.add(app)) p.startup.remove(app);
  });
  String _startupLabel(DeskApp app) => session.prefs.startup.contains(app) ? '禁用(D)' : '启用(E)';

  Future<void> _clearHistory() async {
    final yes = await WinDialog.confirm(
      context,
      title: '删除使用历史记录',
      message: '要清除本次桌面会话的应用使用统计吗？正在运行的应用不会关闭。',
      accept: '删除',
    );
    if (yes && mounted && !window.closed) update(session.clearUsage);
  }

  List<MenuItem> _actions(_Line? line) {
    if (line == null) return [MenuItem(title: '运行新任务(N)', onPressed: _newTask)];
    final item = line.item;
    if (item is TaskGroup) {
      return [MenuItem(title: folded.contains(item) ? '展开' : '折叠', onPressed: () => _toggle(item))];
    }
    if (item is TaskRow) {
      final target = _image(item);
      return [
        if (item.application)
          MenuItem(title: expanded.contains(item.id) ? '折叠(C)' : '展开(E)', onPressed: () => _toggle(item.id)),
        if (item.window case final w?) ...[
          MenuItem(title: '切换到(S)', onPressed: () => _switchTo(item)),
          MenuItem(title: '最小化(N)', disabled: w.minimized, onPressed: w.minimize),
          MenuItem(title: '最大化(X)', disabled: !w.resizable || w.maximized, onPressed: () => w.arrange(.maximized)),
          const MenuItem.divider(),
        ],
        MenuItem(
          title: '结束任务(E)',
          disabled: item.locked,
          onPressed: () => _end(item, force: page == .details),
        ),
        if (page == .details) ...[
          const MenuItem.divider(),
          MenuItem(
            title: '设置优先级(P)',
            disabled: item.locked,
            children: [
              for (final value in TaskPriority.values)
                MenuItem(
                  title: value.title,
                  selected: monitor.system.policy(item.first.pid).priority == value,
                  disabled: item.locked,
                  onPressed: () => _priority(item.first, value),
                ),
            ],
          ),
          MenuItem(title: '设置相关性(F)', disabled: item.locked, onPressed: () => _affinity(item.first)),
        ],
        if (page == .processes)
          MenuItem(
            title: '资源值(V)',
            children: [
              for (final field in <_Field>[.memory, .disk, .network])
                MenuItem(
                  title: field.label,
                  children: [
                    MenuItem(
                      title: '百分比',
                      selected: percent.contains(field),
                      onPressed: () => update(() => percent.add(field)),
                    ),
                    MenuItem(
                      title: '值',
                      selected: !percent.contains(field),
                      onPressed: () => update(() => percent.remove(field)),
                    ),
                  ],
                ),
            ],
          ),
        const MenuItem.divider(),
        if (page != .details)
          MenuItem(
            title: '转到详细信息(D)',
            onPressed: () => _show(.details, id: item.first.pid),
          ),
        if (item.first.service case final service?)
          MenuItem(
            title: '转到服务(S)',
            onPressed: () => _show(.services, id: service),
          ),
        MenuItem(
          title: '打开文件所在的位置(O)',
          disabled: target == null,
          onPressed: () {
            if (target != null) session.launch(.explorer, file: target, newWindow: true);
          },
        ),
        MenuItem(title: '属性(R)', onPressed: () => _properties(item)),
      ];
    }
    if (item is TaskService) {
      final pid = monitor.pidFor(item);
      return [
        MenuItem(
          title: '开始(S)',
          disabled: pid != null || !monitor.system.canStart(item),
          onPressed: () => monitor.setService(item, true),
        ),
        MenuItem(
          title: '停止(T)',
          disabled: pid == null || item.locked,
          onPressed: () => monitor.setService(item, false),
        ),
        MenuItem(
          title: '重新启动(R)',
          disabled: pid == null || !monitor.system.canStart(item),
          onPressed: () => monitor.setService(item, true, restart: true),
        ),
        const MenuItem.divider(),
        MenuItem(
          title: '转到详细信息(D)',
          disabled: pid == null,
          onPressed: () => _show(.details, id: pid),
        ),
        MenuItem(title: '属性(R)', onPressed: () => _serviceInfo(item)),
      ];
    }
    if (item is DeskApp) {
      return [
        if (page == .startup) MenuItem(title: _startupLabel(item), onPressed: () => _startup(item)),
        MenuItem(title: '打开应用', onPressed: () => session.launch(item)),
        if (page == .history) MenuItem(title: '删除使用历史记录', onPressed: _clearHistory),
      ];
    }
    return [
      MenuItem(title: expanded.contains(_User.current) ? '折叠(C)' : '展开(E)', onPressed: () => _toggle(_User.current)),
      MenuItem(title: '锁定(L)', onPressed: () => session.screen.value = .locked),
      MenuItem(
        title: '管理用户账户',
        onPressed: () => session.launch(.settings, page: 'account'),
      ),
    ];
  }

  List<Widget> _intro() {
    if (page == .history) {
      final start = session.started;
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 9, 8, 2),
          child: Text(
            '自 ${start.year}/${start.month}/${start.day} 起当前用户的资源使用量',
            style: .new(maxLines: 1, textOverflow: .ellipsis),
          ),
        ),
        Div(
          style: .new(alignment: .centerLeft, width: '100%'),
          child: WinCommandButton(
            key: const ValueKey('task-history-clear'),
            height: 25,
            style: Style(color: link, fontSize: 12),
            onPressed: _clearHistory,
            child: '删除使用历史记录',
          ),
        ),
        const SizedBox(height: 5),
      ];
    }
    if (page == .users) return [const SizedBox(height: 14)];
    return const [];
  }

  TaskRow? get _quickTask => monitor.apps.where((a) => a.id == _quickSelected).firstOrNull;
  Widget _compactBody() {
    final apps = monitor.apps;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent || apps.isEmpty) return .ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.enter && _quickTask != null) {
          _switchTo(_quickTask!);
          return .handled;
        }
        if (key != LogicalKeyboardKey.arrowUp && key != LogicalKeyboardKey.arrowDown) return .ignored;
        final current = apps.indexWhere((a) => a.id == _quickSelected);
        final i = (current + (key == LogicalKeyboardKey.arrowUp ? -1 : 1)).clamp(0, apps.length - 1);
        update(() => _quickSelected = apps[i].id);
        final position = _compactScroll.position;
        final target = (i * 39.0).clamp(0.0, position.maxScrollExtent);
        if (target < position.pixels || target + 39 > position.pixels + position.viewportDimension) {
          _compactScroll.jumpTo(target);
        }
        return .handled;
      },
      child: WinScrollFrame(
        verticalStep: 39,
        child: Scroll.sliver(
          controller: _compactScroll,
          slivers: [
            SliverPadding(
              padding: const .symmetric(vertical: 4),
              sliver: SliverList.builder(
                itemCount: apps.length,
                itemBuilder: (context, i) {
                  final task = apps[i];
                  return SizedBox(
                    height: 39,
                    child: WinContextMenu(
                      getItems: () => [
                        MenuItem(title: '切换到(S)', onPressed: () => _switchTo(task)),
                        MenuItem(title: '结束任务(E)', onPressed: () => _end(task)),
                        MenuItem(title: '运行新任务(N)', onPressed: _newTask),
                      ],
                      child: WinSelectionItem(
                        key: ValueKey('quick-${task.first.app!.name}'),
                        selected: _quickSelected == task.id,
                        style: const Style(alignment: .centerLeft),
                        onSelect: () => update(() => _quickSelected = task.id),
                        onOpen: () => _switchTo(task),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          child: Row(
                            children: [
                              ShellIcon(task.first.icon, size: 24),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  task.name,
                                  style: .new(fontSize: 13, color: ink, maxLines: 1, textOverflow: .ellipsis),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _primary() {
    if (compact) {
      if (_quickTask case final task?) _end(task);
      return;
    }
    final item = selected?.item;
    if (item is TaskRow) {
      _end(item, force: page == .details);
    } else if (page == .startup && item is DeskApp) {
      _startup(item);
    } else if (page == .users && item == _User.current) {
      session.screen.value = .locked;
    } else if (page == .services && item is TaskService && !item.locked) {
      monitor.setService(item, monitor.pidFor(item) == null);
    }
  }

  Widget _footer(double height, double width) {
    final item = selected?.item;
    final task = compact
        ? _quickTask
        : item is TaskRow
        ? item
        : null;
    String? command;
    bool enabled = false;
    if (compact || page == .processes || page == .details || page == .users && item is TaskRow) {
      command = '结束任务(E)';
      enabled = task != null && !task.locked;
    } else if (page == .users) {
      command = '锁定(L)';
      enabled = item == _User.current;
    } else if (page == .startup) {
      command = item is DeskApp ? _startupLabel(item) : '启用(E)';
      enabled = item is DeskApp;
    } else if (page == .services) {
      command = item is TaskService && monitor.pidFor(item) != null ? '停止(T)' : '开始(S)';
      enabled = item is TaskService && !item.locked && (monitor.pidFor(item) != null || monitor.system.canStart(item));
    }
    final short = width < 410;
    final label = compact ? '详细信息(D)' : '简略信息(D)';
    return Div(
      style: .new(
        height: height,
        padding: const .only(left: 5, right: 9),
        bgColor: paper,
        border: .only(borderTop: .new(borderColor: .new(dark ? 0xff606060 : 0xffaaaaaa))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: WinCommandButton(
                    key: const ValueKey('tasks-compact'),
                    semanticLabel: label,
                    height: height - 8,
                    style: const Style(padding: EdgeInsets.symmetric(horizontal: 3)),
                    onPressed: _switchCompact,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Div(
                          style: .new(
                            width: 20,
                            height: 20,
                            borderRadius: const BorderRadius.all(.circular(999)),
                            border: .all(borderColor: muted),
                          ),
                          child: Center(child: WinIcon(compact ? .down : .up, size: 12, color: ink)),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label,
                            style: .new(fontSize: 13, color: ink, maxLines: 1, textOverflow: .ellipsis),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!compact && page == .performance)
                  Flexible(
                    child: WinCommandButton(
                      key: const ValueKey('tasks-resource-monitor'),
                      height: 27,
                      style: Style(color: link, fontSize: 12),
                      onPressed: _openResources,
                      child: '打开资源监视器',
                    ),
                  ),
                if (!compact && page == .performance && width >= 450)
                  Flexible(
                    child: WinCommandButton(
                      key: const ValueKey('tasks-resource-details'),
                      height: 27,
                      style: Style(color: link, fontSize: 12),
                      onPressed: _resourceDetails,
                      child: '查看资源使用详情',
                    ),
                  ),
              ],
            ),
          ),
          if (rate == .paused && !compact && width >= 570)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Text('已暂停', style: .new(color: muted)),
            ),
          if (command != null)
            WinButton(
              key: const ValueKey('tasks-primary'),
              disabled: !enabled,
              onTap: (_) => _primary(),
              style: Style(
                minWidth: short ? 80 : 88,
                minHeight: 25,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                fontSize: 13,
                lineHeight: 1.23,
                maxLines: 1,
              ),
              child: command,
            ),
        ],
      ),
    );
  }
}
