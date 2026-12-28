part of 'pages.dart';

extension _Privacy on _Page {
  List<Widget> permissions() => [
    heading('历史记录', first: true),
    note('使用这台设备上的历史记录改进搜索建议。记录只保留在当前桌面会话中。'),
    toggle('在此设备上搜索历史记录', prefs.keepSearchHistory, (value) {
      change(() => prefs.keepSearchHistory = value);
      if (!value) session.clearSearchHistory();
    }, id: 'search-history'),
    note('关闭时会清除最近应用、文件搜索、“运行”的命令记录和示例浏览器的访问历史，不移除收藏夹。', weak: true),
    button('清除设备搜索历史记录', () {
      session.clearSearchHistory();
      local(() => result = '已清除设备搜索历史记录。');
    }, id: 'clear-search'),
    if (result != null) note(result!, weak: true),
    heading('最近使用的文件'),
    toggle('记录在本设备上打开的文件', files.recordVisits, (value) {
      files.recordVisits = value;
      if (!value) files.clearRecent();
      local(() => result = null);
    }, id: 'record-files'),
    note('此设置与“快速访问”和任务栏跳转列表共用。关闭将移除最近文件列表，不会删除文件。', weak: true),
    button('清除文件历史记录', files.recent.isEmpty ? null : files.clearRecent, id: 'clear-files'),
    to(.start, label: '选择是否显示最近打开的项目'),
    to(.indexing),
  ];

  Future<void> _ignore() async {
    final folder = await VirtualFileDialog.folder(context, title: '排除文件夹', start: files.profile);
    if (folder == null || !mounted || !files.available(folder)) return;
    if (prefs.ignoredFolders.contains(folder.id)) {
      await message('排除文件夹', '已排除该文件夹。');
      return;
    }
    change(() => prefs.ignoredFolders.add(folder.id));
  }

  List<Widget> indexing() {
    final excluded = prefs.ignoredFolders;
    final folders = <int, Entry>{};
    if (excluded.isNotEmpty) {
      for (final root in [files.computer, files.network, files.recycle]) {
        for (final item in root.descendants) {
          if (excluded.contains(item.id)) folders[item.id] = item;
        }
      }
    }
    return [
      heading('索引状态', first: true),
      note('已编入索引：${session.indexedFiles('').length} 个项目', bottom: 5),
      note('文件名和文件夹更改后立即更新。仅搜索虚拟桌面的本地文件。', weak: true),
      heading('查找我的文件'),
      option(
        '经典',
        !prefs.searchAll,
        () => change(() => prefs.searchAll = false),
        subtitle: '仅搜索用户文件夹，包括桌面、文档、下载、图片、音乐和视频。',
      ),
      option('增强', prefs.searchAll, () => change(() => prefs.searchAll = true), subtitle: '搜索这台电脑的所有驱动器，包括已插入的存储卡。'),
      heading('排除的文件夹'),
      note('Windows 搜索将跳过以下目录及其子目录。仍可在文件资源管理器中直接搜索。', weak: true),
      addItem('添加排除的文件夹', _ignore, id: 'exclude-folder'),
      for (final id in excluded)
        item(
          value: 'excluded-$id',
          title: folders[id]?.path ?? '不可用的文件夹',
          description: folders[id] == null || !files.available(folders[id]!) ? '位置已移除或暂时不可用' : null,
          icon: const ShellIcon('folder', size: 28),
          content: () => [
            commands({
              '删除': () {
                change(() => excluded.remove(id));
                expanded = null;
              },
            }),
          ],
        ),
      if (excluded.isEmpty) note('没有排除的文件夹。', weak: true),
      const SizedBox(height: 18),
      link('打开 Windows 搜索', () => session.show(.search), icon: .search),
    ];
  }

  List<Widget> privacy() => [
    heading('更改隐私选项', first: true),
    toggle('允许 Windows 跟踪应用启动，以改进“开始”菜单和搜索结果', prefs.trackUsage, session.setUsageTracking, id: 'track-usage'),
    note('关闭会清除本次会话的启动计数、应用运行时长及流量统计。重新开启只从当前时间算起。', weak: true),
    button('删除使用历史记录', () {
      session.clearUsage();
      local(() => result = '已清除使用历史记录。');
    }, id: 'clear-usage'),
    if (result != null) note(result!, weak: true),
    link('查看应用历史记录', () => session.launch(.tasks, page: 'history')),
    to(.networkUsage),
    to(.permissions),
    heading('应用权限'),
    note('下列权限仅控制示例应用可使用的模拟信号，不连接本机的任何传感器。', weak: true),
    for (final target in [SettingPage.location, SettingPage.camera, SettingPage.microphone])
      action(
        target.title,
        WinIcon(target.icon, size: 20),
        () => open(target),
        trailing: const WinIcon(.right, size: 13),
      ),
  ];

  List<Widget> access(DeviceAccess permission) {
    final title = page.title;
    final allowed = device.access[permission]!;
    final available = permission != .location || device.locationServices;
    final blocked = device.denied[permission]!;
    final settings = device.accepts(permission, .settings);
    final apps = <DeskApp>[
      .settings,
      .edge,
      if (permission == .location) .calendar,
      if (permission == .camera) .photos,
    ];
    String last(DeskApp app) {
      final used = device.lastAccess[(permission, app)];
      return used == null ? '' : '上次访问：${FileStore.formatTime(prefs.localTime(used))}';
    }

    return [
      if (permission == .location) ...[
        heading('允许访问此设备上的位置信息', first: true),
        toggle(
          '此设备的定位服务',
          device.locationServices,
          (v) => device.change(() {
            device.locationServices = v;
            if (!v) expanded = null;
          }),
          id: 'device-location',
        ),
      ],
      heading('允许应用访问你的$title', first: permission != .location),
      note(switch (permission) {
        .location => '开启定位服务后，可以选择允许哪些应用访问默认位置。',
        .camera => '打开后，可以为每个应用控制相机访问权限。仅提供虚拟相机的示例画面。',
        .microphone => '打开后，可以为每个应用控制麦克风访问权限。仅提供虚拟麦克风的示例信号。',
      }, weak: true),
      Div(
        semantics: .new(label: '允许应用访问你的$title'),
        child: toggle(
          '',
          allowed,
          available
              ? (v) => device.change(() {
                  device.access[permission] = v;
                  if (!v) expanded = null;
                })
              : null,
          id: 'allow-${permission.name}',
        ),
      ),
      if (permission == .location) ...[
        heading('默认位置'),
        select<String>(
          '在无法确定更精确的位置时使用',
          device.location,
          {for (final city in VirtualDevice.cities) city: city},
          (city) => device.change(() => device.location = city),
          id: 'default-location',
        ),
      ],
      heading('选择哪些应用可以访问你的$title'),
      for (final app in apps.where(prefs.installed))
        block(
          LayoutBuilder(
            builder: (context, box) {
              final control = WinSwitch(
                key: ValueKey('${permission.name}-${app.name}'),
                value: !blocked.contains(app),
                disabled: !allowed || !available,
                label: blocked.contains(app) ? '关' : '开',
                onChanged: (value) => device.change(() {
                  if (value) {
                    blocked.remove(app);
                  } else {
                    blocked.add(app);
                    if (app == .settings) expanded = null;
                  }
                }),
              );
              final caption = group([
                Text(app.title, style: .new(fontSize: 14)),
                if (last(app).isNotEmpty) Text(last(app), style: .new(fontSize: 12, color: muted)),
              ]);
              final narrow = box.maxWidth < scale * 280;
              return Row(
                children: [
                  app.icon(32),
                  const SizedBox(width: 12),
                  Expanded(child: narrow ? group([caption, const SizedBox(height: 10), control]) : caption),
                  if (!narrow) ...[
                    const SizedBox(width: 8),
                    Div(
                      semantics: .new(label: app.title),
                      child: control,
                    ),
                  ],
                ],
              );
            },
          ),
          bottom: 24,
        ),
      heading('测试访问'),
      if (!settings)
        note('“设置”没有访问权限。请检查上面的开关。', weak: true)
      else
        switch (permission) {
          .camera => group([
            if (expanded == permission)
              block(
                const SizedBox(
                  width: 340,
                  child: Div(
                    style: .new(aspectRatio: 16 / 9, width: '100%'),
                    child: WallpaperPicture(.ocean, fit: BoxFit.cover),
                  ),
                ),
              ),
            button(expanded == permission ? '关闭预览' : '预览示例画面', () {
              if (expanded == permission || device.requestSample(permission, .settings)) expand(permission);
            }, id: 'camera-preview'),
          ]),
          .microphone => _MicTest(level: device.micLevel),
          .location => group([
            if (expanded == permission) note('默认位置：${device.location}', emphasis: true),
            button('获取默认位置', () {
              if (device.requestSample(permission, .settings)) local(() => expanded = permission);
            }, id: 'locate'),
          ]),
        },
      if (permission == .microphone) to(.sound, label: '管理麦克风和音量'),
      heading('$title访问历史记录'),
      button(
        '清除',
        device.lastAccess.keys.any((k) => k.$1 == permission)
            ? () => device.change(() => device.lastAccess.removeWhere((k, _) => k.$1 == permission))
            : null,
        id: 'clear-access',
      ),
    ];
  }
}
