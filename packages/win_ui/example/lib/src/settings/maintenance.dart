part of 'pages.dart';

extension _Maintenance on _Page {
  String _when(DateTime time) => FileStore.formatTime(prefs.localTime(time));

  Widget _state(WinSymbol icon, String text, String detail, {WinSeverity severity = .info}) {
    final tint = prefs.highContrast
        ? prefs.foreground
        : switch (severity) {
            .success => Color(dark ? 0xff6ccb5f : 0xff10893e),
            .error => Color(dark ? 0xffff99a4 : 0xffb90019),
            .warning => Color(dark ? 0xffffcc00 : 0xffca5010),
            .info => accent,
          };
    return row(
      SizedBox.square(
        dimension: 45,
        child: Stack(
          children: [
            WinIcon(icon, size: 39, color: accent),
            if (severity != .info)
              Positioned(
                right: 0,
                bottom: 0,
                child: Div(
                  style: .new(borderRadius: const BorderRadius.all(.circular(999)), bgColor: prefs.surface),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: WinIcon(severity.symbol, size: 19, color: tint),
                  ),
                ),
              ),
          ],
        ),
      ),
      group([
        Text(text, style: .new(fontSize: 20, lineHeight: 1.36)),
        if (detail.isNotEmpty) Text(detail, style: .new(color: muted, fontSize: 13, lineHeight: 1.55)),
      ]),
    );
  }

  List<Widget> updates() {
    final phase = device.phase;
    final checked = device.checked;
    final installed = device.installed;
    final status = switch (phase) {
      .idle => '检查更新',
      .checking => '正在检查更新…',
      .offline => '无法连接到更新服务',
      .available => '有可用更新',
      .installing => '正在安装更新…',
      .ready => '需要重启',
      .current => '你使用的是最新版本',
      .paused => '更新已暂停',
    };
    final detail = phase == .paused
        ? '恢复更新的时间：${_when(device.pausedUntil!)}'
        : checked == null
        ? 'Windows 10，版本 22H2'
        : '上次检查时间：${_when(checked)}';
    return [
      _state(
        .update,
        status,
        detail,
        severity: switch (phase) {
          .current => .success,
          .ready || .paused => .warning,
          .offline => .error,
          _ => .info,
        },
      ),
      if (device.updating)
        block(
          Div(
            semantics: .new(mergeDescendants: true, label: status),
            child: Progress(style: .new(height: 4, border: .all(borderWidth: 0))),
          ),
        ),
      if (phase == .offline) ...[note('请检查网络连接，然后重试。'), to(.network, label: '检查网络状态')],
      if (phase == .available || phase == .installing || phase == .ready) ...[
        note('适用于基于 x64 的系统的 Windows 10 版本 22H2 累积更新', emphasis: true, bottom: 6),
        note('桌面演示更新  ·  19045.${device.revision + 1}  ·  62 MB', weak: true),
      ],
      if (phase == .ready)
        button('立即重启', () => session.requestPower(context), id: 'restart-update')
      else if (phase == .available)
        button('下载并安装', device.installUpdate, id: 'install-update')
      else if (phase == .paused)
        button('继续更新', () {
          device.pauseUpdates(false);
          device.checkUpdates();
        }, id: 'resume-update')
      else if (!device.updating)
        button(phase == .offline ? '重试' : '检查更新', device.checkUpdates, id: 'check-updates'),
      note('更新仅在此示例桌面中模拟。不会请求网络、下载补丁或重启你的计算机。', weak: true),
      if (phase != .ready && phase != .paused)
        action(
          '暂停更新 7 天',
          const WinIcon(.pause, size: 19),
          device.updating ? null : () => device.pauseUpdates(true),
          id: 'pause-updates',
        ),
      action(
        '查看更新历史记录',
        const WinIcon(.recent, size: 20),
        () => expand('history'),
        id: 'update-history',
        trailing: WinIcon(expanded == 'history' ? .up : .down, size: 13),
      ),
      if (expanded == 'history') ...[
        if (installed == null)
          note('尚未安装任何示例更新。', weak: true)
        else
          note('${device.version}  ·  于 ${_when(installed)} 成功安装。'),
        if (installed != null) to(.recovery, label: '卸载最新的示例更新'),
      ],
      action(
        '高级选项',
        const WinIcon(.sliders, size: 20),
        () => expand('update-options'),
        id: 'update-options',
        subtitle: '更新通知、重启选项',
        trailing: WinIcon(expanded == 'update-options' ? .up : .down, size: 13),
      ),
      if (expanded == 'update-options') ...[
        const SizedBox(height: 12),
        toggle(
          '当应用更新需要重启时显示通知',
          device.allowRestartReminder,
          (v) => device.change(() => device.allowRestartReminder = v),
          id: 'update-notify',
        ),
        to(.notifications),
      ],
    ];
  }

  List<Widget> security() {
    final last = device.scanned;
    final issues = device.findings.where(files.available).toList();
    return [
      _state(
        .shield,
        '保护区域',
        '查看这台设备中的虚拟程序与快捷方式。',
        severity: last == null
            ? .info
            : issues.isEmpty
            ? .success
            : .warning,
      ),
      heading('应用和浏览器控制'),
      note('仅检查示例磁盘中未登记的程序和失效的快捷方式，不扫描本机，也不提供防病毒保护。', weak: true),
      if (device.scanning) ...[
        note('正在扫描示例文件…'),
        block(
          const Div(
            semantics: .new(mergeDescendants: true, label: '快速扫描'),
            child: Progress(style: .new(height: 4, border: .all(borderWidth: 0))),
          ),
        ),
        button('取消扫描', device.stopScan, id: 'stop-scan'),
      ] else ...[
        if (last != null) ...[
          block(
            WinInfoBar(
              issues.isEmpty ? '未发现失效的程序或快捷方式。' : '发现 ${issues.length} 个目标不可用的项目。',
              severity: issues.isEmpty ? .success : .warning,
              title: '上次扫描',
            ),
          ),
          note('${_when(last)}  ·  已扫描 ${device.scannedCount} 个虚拟文件', weak: true),
          for (final item in issues)
            action(
              item.name,
              ShellIcon.entry(item, size: 24),
              () => session.launch(.explorer, file: item, newWindow: true),
              id: 'finding-${item.id}',
              subtitle: item.path,
            ),
        ],
        button('快速扫描', () => device.scan(files), id: 'quick-scan'),
      ],
      heading('安全概览'),
      for (final target in [
        SettingPage.signin,
        SettingPage.privacy,
        SettingPage.network,
        SettingPage.update,
        SettingPage.backup,
      ])
        action(
          switch (target) {
            .signin => '帐户保护',
            .privacy => '应用权限',
            .network => '网络连接',
            .update => '设备更新',
            _ => '文件备份',
          },
          WinIcon(target.icon, size: 22, color: accent),
          () => open(target),
          trailing: const WinIcon(.right, size: 12),
        ),
    ];
  }

  Future<void> _destination() async {
    final selected = await VirtualFileDialog.folder(context, title: '选择备份位置', start: device.backupLocation(files));
    if (selected == null || !mounted) return;
    if (!files.available(selected) || !selected.writable) {
      await message('无法备份', '请选择一个可写的文件夹。');
      return;
    }
    if (selected == files.documents || selected.ancestors.contains(files.documents)) {
      await message('无法备份', '不能将备份保存到“文档”或它的子文件夹中。');
      return;
    }
    device.change(() => device.backupDestination = selected);
    local(() => result = null);
  }

  void _backupNow() {
    try {
      final copy = device.backup(files);
      local(() => result = '已将 ${copy.count} 个项目备份到 ${copy.path}');
    } on FileProblem catch (e) {
      message('无法备份', e.message);
    }
  }

  Future<void> _restore(Entry snapshot) async {
    final yes = await confirm('还原文件', '将在“文档”中新建一个文件夹来保存所选版本的内容，现有文件不会被覆盖。', accept: '还原');
    if (!mounted || !yes) return;
    try {
      final folder = device.restore(files, from: snapshot);
      local(() => result = '已还原到 ${folder.path}');
      session.launch(.explorer, file: folder, newWindow: true);
    } on FileProblem catch (e) {
      await message('无法还原', e.message);
    }
  }

  List<Widget> backup() {
    final target = device.backupLocation(files);
    final valid = files.available(target) && target.writable;
    final copies = device.snapshots.where(files.available).toList();
    return [
      heading('使用文件历史记录进行备份', first: true),
      note('保存“文档”文件夹中的当前文件。你可以浏览不同版本，或将备份还原到新的文件夹。'),
      row(
        ShellIcon.entry(target, size: 34),
        group([Text(target.name, style: .new(fontWeight: .w600)), Text(target.path, style: .new(color: muted))]),
      ),
      link('更改备份位置', _destination),
      if (!valid) block(const WinInfoBar('备份位置已不可用，请选择其他文件夹。', severity: .warning)),
      button('立即备份', valid ? _backupNow : null, id: 'backup-now'),
      if (result != null) block(WinInfoBar(result!, severity: .success, onClose: () => local(() => result = null))),
      if (copies.isNotEmpty) ...[
        heading('以前的版本'),
        note('显示最近的八份可用备份。', weak: true),
        for (final copy in copies)
          item(
            value: 'snapshot-${copy.id}',
            title: copy.name,
            icon: const ShellIcon('folder', size: 30),
            description: '${_when(copy.modified)}  ·  ${FileStore.formatBytes(copy.bytes)}',
            content: () => [
              note(copy.path),
              commands({
                '打开文件夹': () => session.launch(.explorer, file: copy, newWindow: true),
                '还原文件': () => _restore(copy),
              }),
            ],
          ),
      ] else
        note('此处还没有可用的备份。', weak: true),
      const SizedBox(height: 12),
      note('所有版本只存在于虚拟磁盘中。退出示例程序后，文件和备份都不会保留。', weak: true),
      to(.storage, label: '查看可用空间'),
    ];
  }

  List<Widget> recovery() => [
    heading('重置显示设置', first: true),
    note('恢复屏幕方向、分辨率、亮度、缩放、对比度和辅助显示选项。你的文件、帐户和已安装的应用都将保留。'),
    button('开始', () async {
      if (!await confirm('重置显示设置', '将恢复默认显示设置，但不会删除任何文件。', accept: '重置') || !mounted) return;
      prefs.restoreDisplay();
      if (mounted) local(() => result = '已恢复默认显示设置。');
    }, id: 'reset-display'),
    if (result != null) block(WinInfoBar(result!, severity: .success, onClose: () => local(() => result = null))),
    heading('返回到上一个版本'),
    if (device.installed != null) ...[
      note('当前版本：${device.version}  ·  安装于 ${_when(device.installed!)}'),
      button(
        '卸载最新的示例更新',
        device.updating
            ? null
            : () async {
                if (!await confirm('卸载最新的示例更新', '返回到版本 19045.${device.revision - 1}？虚拟磁盘文件不受影响。', accept: '卸载') ||
                    !mounted) {
                  return;
                }
                device.rollback();
                local(() => result = '已返回到 ${device.version}。');
              },
        id: 'remove-update',
      ),
    ] else
      note('尚未安装可卸载的更新。', weak: true),
    heading('重新启动'),
    note('关闭所有应用并返回锁屏。此操作只影响当前示例桌面。'),
    button('立即重启', () => session.requestPower(context), id: 'restart'),
    to(.backup, label: '从文件历史记录还原'),
  ];
}
