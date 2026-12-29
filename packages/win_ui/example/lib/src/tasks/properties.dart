part of 'app.dart';

/// 文件页签与资源管理器共用，进程页签按打开时的身份持续读数，不会选中后来启动的同名程序。
class const _ProcessProperties({required final TaskMonitor monitor, required final TaskRow task})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: monitor,
    builder: (context, _) {
      final ids = task.members.map((p) => p.pid).toSet();
      final active = monitor.processes.where((p) => ids.contains(p.pid)).toList();
      final p = active.firstOrNull ?? task.first;
      final app = p.window?.id as AppInstance?;
      final usage = active.fold(const Usage(), (sum, item) => sum + item.usage);
      final policy = monitor.system.policy(p.pid);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ShellIcon(p.icon, size: 32),
              const SizedBox(width: 15),
              Expanded(child: Text(p.name, key: const ValueKey('process-name'))),
            ],
          ),
          const SizedBox(height: 12),
          WinPropertyRow('映像名称:', p.executable),
          WinPropertyRow('进程 ID:', (active.isEmpty ? ids : active.map((p) => p.pid)).join('、')),
          WinPropertyRow('状态:', active.isEmpty ? '已结束' : p.status),
          WinPropertyRow('用户:', p.user ? monitor.session.prefs.user : 'SYSTEM'),
          if (app != null) WinPropertyRow('启动时间:', FileStore.formatTime(app.started)),
          if (p.service case final service?) WinPropertyRow('服务名称:', service.code),
          if (active.length == 1 && app != null) WinPropertyRow('窗口标题:', p.title),
          if (active.length == 1) ...[
            WinPropertyRow('基本优先级:', policy.priority.title),
            WinPropertyRow('相关性:', policy.processors),
          ],
          if (active.isNotEmpty) ...[
            const SizedBox(height: 9),
            WinGroupBox(
              title: '资源使用情况',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WinPropertyRow('CPU:', '${usage.cpu.toStringAsFixed(1)}%'),
                  WinPropertyRow('内存:', '${usage.memory.toStringAsFixed(1)} MB'),
                  WinPropertyRow('磁盘:', '${usage.disk.toStringAsFixed(2)} MB/秒'),
                  WinPropertyRow('网络:', TaskMonitor.networkSpeed(usage.network)),
                ],
              ),
            ),
          ],
          if (task.locked) const Padding(padding: EdgeInsets.only(top: 9), child: Text('这是示例桌面的受保护任务。')),
        ],
      );
    },
  );
}

enum _ServiceTab { general, details }

/// 启动类型是可取消的草稿；手动启动、停止和重启则和任务管理器的服务页同步生效。
class const _ServiceProperties({required final TaskSystem system, required final TaskService service})
    extends StatefulWidget {
  @override
  State<_ServiceProperties> createState() => _ServicePropertiesState();
}

class _ServicePropertiesState extends State<_ServiceProperties> {
  TaskSystem get system => widget.system;
  TaskService get service => widget.service;
  late ServiceStart _draft = system.startType(service);
  bool get dirty => _draft != system.startType(service);

  bool _apply() {
    if (!dirty) return true;
    return system.setStartType(service, _draft);
  }

  Widget _button(String id, String label, bool enabled, VoidCallback action) => WinButton(
    key: ValueKey('service-$id'),
    disabled: !enabled,
    onTap: (_) => action(),
    style: const Style(minWidth: 92, minHeight: 24, padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2)),
    child: label,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: system,
    builder: (context, _) {
      final pid = system.pidFor(service);
      final running = pid != null;
      final mayStart = system.canStart(service);
      return WinPropertySheet<_ServiceTab>(
        title: '${service.title} 的属性 (本地计算机)',
        icon: const ShellIcon('control_panel', size: 16),
        onApply: !service.locked && dirty ? _apply : null,
        height: 392,
        tabs: [
          TabItem(
            value: .general,
            label: const Text('常规'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WinPropertyRow('服务名称:', service.code),
                WinPropertyRow('显示名称:', service.title),
                WinPropertyRow('描述:', service.description),
                const SizedBox(height: 9),
                const Text('可执行文件的路径:'),
                const SizedBox(height: 4),
                Text(service.command),
                const SizedBox(height: 10),
                WinPropertyRow(
                  '启动类型(E):',
                  WinComboBox<ServiceStart>(
                    key: const ValueKey('service-start-type'),
                    value: _draft,
                    disabled: service.locked,
                    semanticLabel: '启动类型',
                    options: [for (final type in ServiceStart.values) SelectOption(value: type, label: type.title)],
                    onChanged: (value) {
                      if (value != null) setState(() => _draft = value);
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 13),
                  child: Div(
                    style: .new(bgColor: .new(0x55888888)),
                    child: SizedBox(height: 1),
                  ),
                ),
                WinPropertyRow('服务状态:', Text(running ? '正在运行' : '已停止', key: const ValueKey('service-status'))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _button('start', '启动(S)', mayStart && !running, () => system.setService(service, true)),
                    _button('stop', '停止(T)', running && !service.locked, () => system.setService(service, false)),
                    _button(
                      'restart',
                      '重新启动(R)',
                      running && mayStart,
                      () => system.setService(service, true, restart: true),
                    ),
                  ],
                ),
                if (service.locked || dirty || !mayStart) ...[
                  const SizedBox(height: 13),
                  Text(
                    service.locked
                        ? '此服务受保护，无法更改。'
                        : dirty
                        ? '应用后更改启动类型，不中断当前服务。'
                        : '服务已被禁用。启用并应用更改后可再次启动。',
                  ),
                ],
              ],
            ),
          ),
          TabItem(
            value: .details,
            label: const Text('详细信息'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WinPropertyRow('服务名称:', service.code),
                WinPropertyRow('登录身份:', service.account),
                WinPropertyRow('进程组:', service.group),
                WinPropertyRow('可执行文件:', service.executable),
                WinPropertyRow('进程 ID:', pid ?? '—'),
                WinPropertyRow('启动类型:', system.startType(service).title),
                WinPropertyRow('访问权限:', service.locked ? '受保护' : '允许控制'),
                const SizedBox(height: 12),
                const Text('此处只管理示例桌面的虚拟服务。'),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class const _ChooseColumns({required final Set<_Field> initial}) extends StatefulWidget {
  @override
  State<_ChooseColumns> createState() => _ChooseColumnsState();
}

class _ChooseColumnsState extends State<_ChooseColumns> {
  late final fields = {...widget.initial};
  @override
  Widget build(BuildContext context) {
    final dark = ThemeModeProvider.isDark(context);
    return WinDialog(
      title: '选择列',
      icon: const ShellIcon('taskmanager', size: 16),
      padding: const EdgeInsets.fromLTRB(15, 11, 15, 14),
      actions: [
        WinButton(
          key: const ValueKey('columns-apply'),
          autofocus: true,
          onTap: (_) => Navigator.pop(context, fields),
          child: '确定',
        ),
        WinButton(onTap: (_) => Navigator.pop(context), child: '取消'),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('选择要在“详细信息”选项卡中显示的列。'),
          const SizedBox(height: 11),
          Div(
            style: .new(
              height: math.max(130, math.min(311, MediaQuery.sizeOf(context).height * .52)),
              options: WinComponents.nativeLines,
              border: .all(borderColor: .new(dark ? 0xff8b8b8b : 0xff828790)),
            ),
            child: WinScrollFrame(
              verticalStep: 24,
              child: Scroll(
                primary: false,

                children: [
                  Padding(
                    padding: const .symmetric(horizontal: 5, vertical: 2),
                    child: Column(
                      crossAxisAlignment: .start,
                      children: [
                        for (final field in _Pages._detailsFields)
                          WinCheckbox(
                            key: ValueKey('column-${field.name}'),
                            label: field.label,
                            value: fields.contains(field),
                            disabled: field == .name,
                            onChanged: (value) => setState(() {
                              if (value) {
                                fields.add(field);
                              } else if (field != .name) {
                                fields.remove(field);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Div(
            style: .new(alignment: .centerRight, width: '100%'),
            child: WinButton(
              key: const ValueKey('columns-reset'),
              onTap: (_) => setState(() {
                fields
                  ..clear()
                  ..addAll(_Pages._defaultDetails);
              }),
              child: '还原默认值',
            ),
          ),
        ],
      ),
    );
  }
}

class const _Affinity({required final String executable, required final int initial}) extends StatefulWidget {
  @override
  State<_Affinity> createState() => _AffinityState();
}

/// 允许暂时取消全部，便于从头选择；空掩码永远不能提交。
class _AffinityState extends State<_Affinity> {
  late int mask = widget.initial;
  @override
  Widget build(BuildContext context) => WinDialog(
    title: '处理器相关性',
    icon: const ShellIcon('taskmanager', size: 16),
    actions: [
      WinButton(
        key: const ValueKey('affinity-apply'),
        autofocus: true,
        disabled: mask == 0,
        onTap: (_) => Navigator.pop(context, mask),
        child: '确定',
      ),
      WinButton(onTap: (_) => Navigator.pop(context), child: '取消'),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('哪些处理器允许运行“${widget.executable}”？'),
        const SizedBox(height: 12),
        WinGroupBox(
          title: '处理器',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WinCheckbox(
                key: const ValueKey('affinity-all'),
                label: '<所有处理器>',
                value: mask == ProcessPolicy.all,
                indeterminate: mask != 0 && mask != ProcessPolicy.all,
                onChanged: (checked) => setState(() => mask = checked ? ProcessPolicy.all : 0),
              ),
              for (var i = 0; i < TaskMonitor.cores; i++)
                WinCheckbox(
                  key: ValueKey('affinity-$i'),
                  label: 'CPU $i',
                  value: mask & (1 << i) != 0,
                  onChanged: (checked) => setState(() => mask = checked ? mask | (1 << i) : mask & ~(1 << i)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
