part of 'pages.dart';

extension _Software on _Page {
  List<DeskApp> get _installed => DeskApp.values.where((app) => app.shownInStart && prefs.installed(app)).toList();

  Future<void> _install(DeskApp app, bool install) async {
    if (!install && !await confirm('卸载“${app.title}”', '将从本桌面卸载应用并取消固定。你的文件不会被删除，可以通过“可选功能”重新安装。', accept: '卸载')) {
      return;
    }
    if (!mounted) return;
    try {
      session.setInstalled(app, install);
      local(() {
        result = '${app.title} ${install ? '已安装' : '已卸载'}';
        expanded = null;
      });
    } on FileProblem catch (e) {
      await message(install ? '无法安装' : '无法卸载', e.message);
    }
  }

  /// 只操作虚拟程序映像。程序正在运行时不强制结束进程或丢弃用户编辑。
  Widget _program(DeskApp app) {
    final installed = prefs.installed(app);
    final optional = DesktopPreferences.optional.contains(app);
    final file = session.applicationFile(app);
    final date = file?.modified;
    return item(
      value: app,
      title: app.title,
      icon: app.icon(31),
      description: installed ? (app == .projects ? '工作区示例' : 'Microsoft Corporation') : '未安装',
      detail: installed && date != null
          ? '${file!.sizeText}    ${ShellClock.date(date, separator: prefs.dateSeparator)}'
          : null,
      content: () => [
        if (installed) ...[
          note(app.process, weak: true, bottom: 7),
          if (file != null && files.available(file))
            link('打开文件所在的位置', () => session.launch(.explorer, file: file, newWindow: true), icon: .folder),
          commands({'打开': () => session.launch(app), if (optional) '卸载': () => _install(app, false)}),
        ] else
          commands({'安装': () => _install(app, true)}),
      ],
    );
  }

  List<Widget> apps() {
    final order = draft ?? 0;
    final query = filter.trim().toLowerCase();
    final results = _installed
        .where((app) => query.isEmpty || app.score(query) >= 0 || app.process.toLowerCase().contains(query))
        .toList();
    results.sort((a, b) {
      final count = switch (order) {
        1 => (session.applicationFile(b)?.bytes ?? 0).compareTo(session.applicationFile(a)?.bytes ?? 0),
        2 => (session.applicationFile(b)?.modified.millisecondsSinceEpoch ?? 0).compareTo(
          session.applicationFile(a)?.modified.millisecondsSinceEpoch ?? 0,
        ),
        _ => a.group.compareTo(b.group),
      };
      return count != 0 ? count : a.title.compareTo(b.title);
    });
    return [
      heading('管理应用', first: true),
      to(.features),
      to(.defaults),
      heading('应用列表'),
      note('在下方搜索或选择一个应用，可以打开它、定位文件或卸载可选应用。'),
      block(
        SizedBox(
          width: 300,
          child: WinSearchBox<String>(
            key: const ValueKey('filter-apps'),
            value: filter,
            placeholder: '搜索此列表',
            onChanged: (v) => local(() {
              filter = v;
              expanded = null;
            }),
          ),
        ),
      ),
      select<int>(
        '排序依据',
        order,
        const {0: '名称', 1: '大小', 2: '安装日期'},
        (v) => local(() => draft = v),
        id: 'apps-order',
        width: 180,
      ),
      note('找到 ${results.length} 个应用', weak: true, bottom: 8),
      if (result != null) note(result!, emphasis: true),
      if (results.isEmpty) note('未找到任何内容。请检查搜索条件。'),
      for (final app in results) _program(app),
    ];
  }

  List<Widget> features() {
    final available = DesktopPreferences.optional.where((app) => !prefs.installed(app));
    return [
      heading('添加功能', first: true),
      if (available.isEmpty)
        note('所有可选功能都已安装。卸载后可以在此重新添加。', weak: true)
      else
        for (final app in available) _program(app),
      if (result != null) note(result!, emphasis: true),
      heading('已安装的功能'),
      if (available.length == DesktopPreferences.optional.length) note('尚未安装可选功能。', weak: true),
      for (final app in DesktopPreferences.optional.where(prefs.installed)) _program(app),
      const SizedBox(height: 24),
      to(.apps),
    ];
  }

  Future<void> _associate(bool picture) async {
    final kind = picture ? FileKind.image : FileKind.text;
    final options = prefs.handlers(kind);
    final selection = await WinDialog.show<DeskApp>(
      context,
      width: 400,
      builder: (dialog) => WinFluent(
        child: WinDialog(
          title: '选择应用',
          actions: [WinButton(onTap: (_) => Navigator.pop(dialog), child: '取消')],
          child: group([
            for (final app in options)
              action(app.title, app.icon(30), () => Navigator.pop(dialog, app), id: 'default-${app.name}'),
          ]),
        ),
      ),
    );
    if (!mounted || selection == null) return;
    prefs.associate(kind, selection);
  }

  List<Widget> defaults() {
    final image = prefs.defaultHandler(.image)!;
    final text = prefs.defaultHandler(.text)!;
    return [
      heading('选择默认应用', first: true),
      for (final (label, app, picture) in [('照片查看器', image, true), ('文本编辑器', text, false)]) ...[
        note(label, bottom: 5),
        block(
          action(app.title, app.icon(32), () => _associate(picture), id: picture ? 'choose-picture' : 'choose-text'),
        ),
      ],
      if (!prefs.installed(.photos)) to(.features, label: '重新安装照片应用'),
      note('图片和文本文件从桌面、开始菜单、运行或资源管理器打开时都会使用这些设置。', weak: true),
      heading('重置为推荐的默认值'),
      button('重置', () {
        change(() {
          prefs.imageInBrowser = false;
          prefs.textInBrowser = false;
        });
        local(() => result = '已重置');
      }),
      if (result != null) note(result!),
    ];
  }

  List<Widget> startup() {
    final apps = _installed;
    apps.sort((a, b) {
      if (draft == 1 && prefs.startup.contains(a) != prefs.startup.contains(b)) {
        return prefs.startup.contains(a) ? -1 : 1;
      }
      return a.group == b.group ? a.title.compareTo(b.title) : a.group.compareTo(b.group);
    });
    return [
      heading('启动应用', first: true),
      note('这些应用可以配置为在登录时启动。列表与任务管理器共享，在重启示例桌面后生效。'),
      link('在任务管理器中打开', () => session.launch(.tasks, page: 'startup')),
      select<int>(
        '排序依据',
        draft ?? 0,
        const {0: '名称', 1: '状态'},
        (v) => local(() => draft = v),
        id: 'startup-order',
        width: 150,
      ),
      for (final app in apps)
        block(
          Row(
            children: [
              app.icon(30),
              const SizedBox(width: 12),
              Expanded(
                child: group([
                  Text(app.title),
                  Text(prefs.startup.contains(app) ? '已启用' : '已禁用', style: .new(color: muted, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 12),
              Div(
                semantics: .new(label: app.title),
                child: WinSwitch(
                  key: ValueKey('startup-${app.name}'),
                  value: prefs.startup.contains(app),
                  onChanged: (on) => change(() {
                    if (on) {
                      prefs.startup.add(app);
                    } else {
                      prefs.startup.remove(app);
                    }
                  }),
                ),
              ),
            ],
          ),
          bottom: 22,
        ),
    ];
  }
}
