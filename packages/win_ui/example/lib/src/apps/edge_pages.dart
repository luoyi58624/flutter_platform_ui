part of 'edge.dart';

extension _Pages on _Edge {
  Widget _page(BuildContext context, double width) {
    if (route == LocalBrowser.home) return _start(context, width);
    if (route == LocalBrowser.favorites || route == LocalBrowser.history) return _visits(route == LocalBrowser.history);
    if (route == LocalBrowser.permissions) return _permissions();
    if (model.query(route) case final query?) return _results(query);
    if (model.setting(route) case final page?) return _settings(page);
    if (model.guide(route) case final app?) return _guide(app);
    if (model.entry(route) case final item?) return _file(item);
    final file = route.startsWith('edge://file/');
    return _document(
      file
          ? '找不到文件'
          : s.device.wlan.online
          ? '此地址不在示例桌面中'
          : '网络连接已断开',
      [
        Text(file ? '文件可能已移走、删除或所在的驱动器已弹出。还原后可以在这里重新查看。' : '此浏览器仅打开内置帮助和虚拟磁盘中的文件。输入搜索词可查找应用、设置和本地文档。'),
        const SizedBox(height: 16),
        if (!s.device.wlan.online) _openSetting(.network),
        WinHyperlink('返回新标签页', onPressed: () => model.go(LocalBrowser.home)),
      ],
    );
  }

  Widget _start(BuildContext context, double width) {
    const white = Color(0xffffffff);
    final narrow = width < 500;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final size = math.min(160.0, math.max(99.0, 108 * scale));
    return Stack(
      fit: StackFit.expand,
      children: [
        const WallpaperPicture(.fjord, fit: BoxFit.cover),
        Div(style: .new(bgColor: .new(s.prefs.dark || s.prefs.highContrast ? 0xb0000d22 : 0x5f011c39))),
        Scroll(
          primary: false,

          children: [
            Padding(
              padding: .fromLTRB(narrow ? 14 : 26, 12, narrow ? 14 : 26, 24),
              child: Column(
                children: [
                  Row(
                    children: [
                      WinIcon(s.device.wlan.online ? .wifi : .globe, color: white),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          s.device.wlan.name ?? '脱机',
                          style: .new(color: white, fontSize: 13, maxLines: 1, textOverflow: .ellipsis),
                        ),
                      ),
                      _homeCommand('收藏夹', .favorite, LocalBrowser.favorites),
                      _homeCommand('历史记录', .recent, LocalBrowser.history),
                    ],
                  ),
                  SizedBox(height: narrow ? 16 : 58),
                  FittedBox(
                    fit: .scaleDown,
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        DeskApp.edge.icon(46),
                        const SizedBox(width: 13),
                        const Text(
                          'Microsoft Edge',
                          style: .new(fontWeight: .w600, color: white, fontSize: 33, lineHeight: 1.2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  Div(
                    style: .new(maxWidth: 606),
                    child: WinSearchBox<String>(
                      key: const ValueKey('edge-search'),
                      placeholder: '搜索应用、设置、文件和帮助',
                      onSubmitted: (q) {
                        if (q.trim().isNotEmpty) model.go(model.search(q.trim()));
                      },
                      style: .new(
                        height: 50,
                        fontSize: 16,
                        borderRadius: .circular(25),
                        padding: const .only(left: 21, right: 6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Wrap(
                    alignment: .center,
                    spacing: 4,
                    runSpacing: 6,
                    children: [
                      for (final app in const [
                        DeskApp.explorer,
                        DeskApp.tasks,
                        DeskApp.settings,
                        DeskApp.notepad,
                        DeskApp.photos,
                        DeskApp.calculator,
                      ])
                        if (s.prefs.installed(app))
                          WinCommandButton(
                            key: ValueKey('help-${app.name}'),
                            style: .new(
                              width: size,
                              borderRadius: .all(const Radius.circular(5)),
                              onHover: .new(bgColor: .new(0x35000000)),
                            ),
                            onPressed: () => model.go(model.app(app)),
                            child: Padding(
                              padding: const .symmetric(vertical: 12),
                              child: Column(
                                mainAxisSize: .min,
                                children: [
                                  Div(
                                    style: .new(
                                      width: 52,
                                      height: 52,
                                      alignment: .center,
                                      bgColor: white,
                                      borderRadius: const .all(Radius.circular(5)),
                                      boxShadow: const [
                                        BoxShadow(blurRadius: 5, color: .new(0x33000000), offset: .new(0, 2)),
                                      ],
                                    ),
                                    child: app.icon(31),
                                  ),
                                  const SizedBox(height: 9),
                                  Text(
                                    app.title,
                                    style: .new(
                                      color: white,
                                      fontSize: 14,
                                      fontWeight: .w500,
                                      textShadow: const [
                                        Shadow(blurRadius: 3, color: .new(0xff001124), offset: .new(0, 1)),
                                      ],
                                      maxLines: 1,
                                      textOverflow: .ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    '桌面使用指南  ·  仅浏览此示例中的内容',
                    style: .new(color: white, fontSize: 13, textAlign: .center),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _homeCommand(String label, WinSymbol icon, String page) => WinCommandButton(
    key: ValueKey('goto-$page'),
    tooltip: label,
    style: const .new(width: 40, height: 38),
    onPressed: () => model.go(page),
    child: WinIcon(icon, size: 19, color: const Color(0xffffffff)),
  );

  Widget _document(String title, List<Widget> body) => Scroll(
    key: PageStorageKey((model.current.id, route, model.revision)),
    primary: false,

    children: [
      Padding(
        padding: const .fromLTRB(22, 28, 22, 42),
        child: Div(
          style: .new(alignment: .topCenter, width: '100%'),
          child: Div(
            style: .new(maxWidth: 765),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                Text(
                  title,
                  style: .new(
                    fontWeight: .w600,
                    fontSize: MediaQuery.sizeOf(context).width < 460 ? 20 : 27,
                    lineHeight: 1.28,
                  ),
                ),
                const SizedBox(height: 18),
                ...body,
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 23, bottom: 9),
    child: Text(title, style: .new(fontSize: 19, fontWeight: .w600)),
  );

  Widget _tile(String id, Widget icon, String title, String text, VoidCallback onTap, {Widget? trailing}) => Div(
    style: .new(
      options: WinComponents.nativeLines,
      border: .only(borderBottom: .new(borderColor: edge)),
    ),
    child: Row(
      children: [
        Expanded(
          child: WinCommandButton(
            key: ValueKey('page-$id'),
            semanticLabel: title,
            style: const Style(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 11)),
            onPressed: onTap,
            child: Row(
              children: [
                SizedBox(width: 27, child: Center(child: icon)),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: .new(color: link, fontSize: 16, fontWeight: .w500, maxLines: 2, textOverflow: .ellipsis),
                      ),
                      if (text.isNotEmpty)
                        Text(
                          text,
                          style: .new(color: muted, fontSize: 13, maxLines: 2, textOverflow: .ellipsis),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );

  Widget _visits(bool history) {
    final rows = history ? s.pageHistory.map((e) => e.route) : model.saved;
    return _document(history ? '历史记录' : '收藏夹', [
      if (history && !s.prefs.keepSearchHistory) const WinInfoBar('未记录此桌面上的搜索历史。'),
      if (rows.isEmpty) Text(history ? '还没有浏览记录。' : '按 Ctrl+D 收藏当前页面。'),
      if (history && rows.isNotEmpty)
        Div(
          style: .new(alignment: AlignmentDirectional.centerStart, width: '100%'),
          child: WinHyperlink(
            '清除浏览历史记录',
            key: const ValueKey('clear-history'),
            onPressed: () async {
              final yes = await WinDialog.confirm(
                context,
                title: '清除浏览历史记录',
                message: '清除本地页面历史记录和最近关闭的标签页？不会移除收藏夹。',
                destructive: true,
                accept: '清除',
              );
              if (yes && alive) model.clearHistory();
            },
          ),
        ),
      for (final (index, page) in rows.indexed)
        _tile(
          'visit-$index',
          WinIcon(history ? .recent : .favorite),
          model.label(page),
          history
              ? '${FileStore.formatTime(s.pageHistory[index].time)}    ${model.display(page)}'
              : model.display(page),
          () => model.go(page),
          trailing: _tool(
            'remove-$index',
            '删除此项',
            .close,
            () => history ? model.clearHistory(page) : model.bookmark(page),
          ),
        ),
    ]);
  }

  Widget _results(String query) {
    final guides = DeskApp.search(query).where(s.prefs.installed).toList();
    final settings = SettingPage.search(query);
    final files = s.indexedFiles(query).take(15).toList();
    return _document('“$query”的搜索结果', [
      if (guides.isEmpty && settings.isEmpty && files.isEmpty) ...[
        const Text('没有匹配的内容。请尝试更短的名称，或检查搜索范围。'),
        _openSetting(.indexing),
      ],
      if (guides.isNotEmpty) _heading('应用和帮助'),
      for (final app in guides)
        _tile(
          'guide-${app.name}',
          app.icon(23),
          app.title,
          '打开使用指南',
          () => model.go(model.app(app)),
          trailing: _tool('launch-${app.name}', '启动${app.title}', .forward, () => s.launch(app)),
        ),
      if (settings.isNotEmpty) _heading('设置'),
      for (final page in settings)
        _tile(
          'setting-${page.name}',
          WinIcon(page.icon, size: 20),
          page.title,
          page.group.title,
          () => model.go(model.settings(page)),
          trailing: _tool('setting-${page.name}', '在设置中打开', .forward, () => s.launch(.settings, page: page.name)),
        ),
      if (files.isNotEmpty) _heading('此电脑'),
      for (final e in files)
        _tile('file-${e.id}', ShellIcon.entry(e, size: 23), e.name, e.path, () => model.go(model.file(e))),
    ]);
  }

  Widget _file(Entry item) {
    final image = item.kind == .image;
    final text = item.kind == .text;
    final child = image
        ? WinZoomView(contentSize: WallpaperPicture.dimensions(item), child: WallpaperPicture.entry(item))
        : text
        ? WinTextEditor(
            key: ValueKey((item.id, item.modified, item.text)),
            value: item.text,
            readOnly: true,

            fixedScrollbars: false,
            style: const .new(softWrap: true, fontSize: 16, padding: .all(20)),
          )
        : _document(item.name, [Text(item.path), _heading(item.type), if (!item.folder) Text(item.sizeText)]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Div(
          style: .new(bgColor: chrome),
          child: Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.name,
                  style: .new(color: ink, fontSize: 13, maxLines: 1, textOverflow: .ellipsis),
                ),
              ),
              if (text || image && s.prefs.installed(.photos))
                _tool(
                  'open-file',
                  image ? '在照片中打开' : '使用记事本编辑',
                  .forward,
                  () => s.launch(image ? .photos : .notepad, file: item),
                ),
              _tool('locate', '在资源管理器中显示', .folder, () => s.launch(.explorer, file: item, newWindow: true)),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  Widget _permissions() => ListenableBuilder(
    listenable: s.device,
    builder: (context, _) => _document('站点权限', [
      const Text('这些示例只使用虚拟设备。允许或阻止 Microsoft Edge 的访问，可在隐私设置中更改。'),
      for (final permission in DeviceAccess.values) ...[
        _heading(_sensorName(permission)),
        if (!s.device.accepts(permission, .edge))
          WinInfoBar('当前已阻止浏览器访问${_sensorName(permission)}。', severity: .warning)
        else if (_site[permission] == true)
          switch (permission) {
            .location => Text('默认位置：${s.device.location}'),
            .microphone => Text('示例麦克风音量：${s.device.micLevel}%'),
            .camera => const Div(
              style: .new(alignment: .centerLeft, width: '100%'),
              child: SizedBox(
                width: 320,
                child: Div(
                  style: .new(aspectRatio: 16 / 9, width: '100%'),
                  child: WallpaperPicture(.ocean, fit: BoxFit.cover),
                ),
              ),
            ),
          },
        const SizedBox(height: 9),
        Wrap(
          spacing: 15,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (s.device.accepts(permission, .edge))
              Button(
                key: ValueKey('sample-${permission.name}'),
                onTap: (_) => _access(permission),
                child: _site[permission] == true ? '停止访问' : '测试访问',
              ),
            _openSetting(SettingPage.byId(permission.name)!),
          ],
        ),
      ],
    ]),
  );

  String _sensorName(DeviceAccess permission) => switch (permission) {
    .location => '位置',
    .camera => '摄像头',
    .microphone => '麦克风',
  };
}
