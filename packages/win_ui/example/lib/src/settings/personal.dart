part of 'pages.dart';

/// 背景、锁屏、颜色、主题和开始菜单共享同一个小比例桌面预览，避免在预览中挂载第二套窗口。
extension _PersonalSettings on _Page {
  static const _wallpapers = [Wallpaper.windows, Wallpaper.dusk, Wallpaper.ocean, Wallpaper.aurora, Wallpaper.dunes];
  Widget _preview({bool locked = false, bool showMenu = false}) => block(
    SizedBox(
      width: 420,
      child: Div(
        style: .new(aspectRatio: 16 / 9, width: '100%'),
        child: _AppearancePreview(prefs: prefs, locked: locked, showMenu: showMenu, now: session.localNow),
      ),
    ),
    bottom: 22,
  );

  Widget _images({bool locked = false}) {
    final current = locked ? prefs.lockWallpaper ?? prefs.wallpaper : prefs.wallpaper;
    return block(
      Wrap(
        spacing: 5,
        runSpacing: 5,
        children: [
          for (final image in _wallpapers)
            _pictureButton(
              image,
              current == image,
              () => change(() {
                if (locked) {
                  prefs.lockWallpaper = image;
                } else {
                  prefs.wallpaper = image;
                  prefs.showWallpaper = true;
                }
              }),
            ),
        ],
      ),
      bottom: 12,
    );
  }

  Widget _pictureButton(Wallpaper image, bool selected, VoidCallback onTap) => WinCommandButton(
    key: ValueKey(image),
    tooltip: image.title,
    style: const .new(width: 80, height: 80),
    onPressed: onTap,
    selected: selected,
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: Stack(
        fit: StackFit.expand,
        children: [
          WallpaperPicture(image, fit: BoxFit.cover),
          if (selected)
            Positioned(
              right: 0,
              top: 0,
              child: Div(
                style: .new(bgColor: accent),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: WinIcon(.check, size: 12, color: Color(0xffffffff)),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Future<void> _browsePicture({bool locked = false}) async {
    final selection = await VirtualFileDialog.open(
      context,
      title: '选择图片',
      filter: .pictures,
      start: files.resolve(r'图片\壁纸') ?? files.pictures,
    );
    if (!mounted || selection == null) return;
    if (selection.kind != .image || selection.png == null && Wallpaper.fromFile(selection.target) == null) {
      await message('选择图片', '请选择此桌面中的图片。');
      return;
    }
    prefs.usePicture(selection, locked: locked);
  }

  Future<void> _custom({bool background = false}) async {
    final color = await WinColorPicker.show(
      context,
      initial: background ? prefs.background : accent,
      title: background ? '选择自定义背景色' : '选择自定义主题色',
    );
    if (!mounted || color == null) return;
    change(() {
      if (background) {
        prefs.background = color;
        prefs.wallpaper = .solid;
      } else {
        prefs.accent = color;
      }
    });
  }

  List<Widget> background() => [
    _preview(),
    if (!prefs.showWallpaper) ...[note('已关闭背景图像显示。可以在“轻松使用”中重新打开。', weak: true), to(.text, label: '显示桌面背景图像')],
    select<bool>(
      '背景',
      prefs.wallpaper == .solid,
      const {false: '图片', true: '纯色'},
      (solid) => change(() {
        prefs.wallpaper = solid ? .solid : .windows;
        prefs.showWallpaper = true;
      }),
      id: 'background-kind',
    ),
    if (prefs.wallpaper != .solid) ...[
      note('选择图片', bottom: 9),
      _images(),
      button('浏览', _browsePicture, id: 'browse-image'),
      select<BoxFit>(
        '选择契合度',
        prefs.fit,
        const {.cover: '填充', .contain: '适应', .fill: '拉伸', .none: '居中', .scaleDown: '缩小'},
        (v) => change(() => prefs.fit = v),
        id: 'wallpaper-fit',
      ),
    ] else ...[
      note('选择背景色', bottom: 10),
      block(WinColorPalette(value: prefs.background, onChanged: (v) => change(() => prefs.background = v))),
      link('自定义颜色', () => _custom(background: true), icon: .add),
    ],
    to(.colors),
    to(.lock),
  ];

  List<Widget> colors() {
    if (prefs.highContrast) return [_preview(showMenu: true), note('高对比度会暂时替代普通配色。关闭后可以继续编辑主题色。'), to(.contrast)];
    final mode = prefs.customColors || prefs.shellDark != prefs.dark
        ? 'custom'
        : prefs.dark
        ? 'dark'
        : 'light';
    return [
      _preview(showMenu: true),
      select<String>(
        '选择颜色',
        mode,
        const {'light': '浅色', 'dark': '深色', 'custom': '自定义'},
        (v) => change(() {
          prefs.customColors = v == 'custom';
          if (!prefs.customColors) {
            prefs.dark = prefs.shellDark = v == 'dark';
            if (!prefs.shellDark) prefs.accentOnShell = false;
          }
        }),
        id: 'color-mode',
        bottom: 18,
      ),
      if (mode == 'custom') ...[
        note('选择你的默认 Windows 模式', bottom: 12),
        option(
          '浅色',
          !prefs.shellDark,
          () => change(() {
            prefs.shellDark = false;
            prefs.accentOnShell = false;
          }),
          bottom: 12,
        ),
        option('深色', prefs.shellDark, () => change(() => prefs.shellDark = true)),
        note('选择默认应用模式', bottom: 12),
        option('浅色', !prefs.dark, () => change(() => prefs.dark = false), bottom: 12),
        option('深色', prefs.dark, () => change(() => prefs.dark = true)),
      ],
      toggle('透明效果', prefs.transparency, (v) => change(() => prefs.transparency = v), id: 'shell-effects'),
      heading('选择主题色'),
      check('从我的背景自动选取一种主题色', prefs.automaticAccent, (v) => change(() => prefs.automaticAccent = v), id: 'color-auto'),
      note('最近使用的颜色', bottom: 8),
      block(
        WinColorPalette(
          key: const ValueKey('recent-colors'),
          value: accent,
          colors: prefs.recentAccents,
          onChanged: (v) => change(() => prefs.accent = v),
        ),
      ),
      note('Windows 颜色', bottom: 8),
      block(
        WinColorPalette(
          key: const ValueKey('windows-colors'),
          value: accent,
          onChanged: (v) => change(() => prefs.accent = v),
        ),
      ),
      link('自定义颜色', _custom, icon: .add),
      heading('在以下区域显示主题色'),
      check(
        '“开始”菜单、任务栏和操作中心',
        prefs.accentOnShell,
        prefs.shellDark ? (v) => change(() => prefs.accentOnShell = v) : null,
        id: 'shell-accent',
      ),
      check('标题栏和窗口边框', prefs.accentOnWindows, (v) => change(() => prefs.accentOnWindows = v), id: 'window-accent'),
      to(.contrast),
    ];
  }

  List<Widget> lock() => [
    _preview(locked: true),
    select<bool>(
      '背景',
      prefs.lockWallpaper != null,
      const {false: '使用桌面背景', true: '图片'},
      (v) => change(() => prefs.lockWallpaper = v ? Wallpaper.windows : null),
      id: 'lock-kind',
    ),
    note('选择图片', bottom: 9),
    _images(locked: true),
    button('浏览', () => _browsePicture(locked: true)),
    toggle('在锁屏界面上显示日历中的日程', prefs.lockAgenda, (v) => change(() => prefs.lockAgenda = v)),
    button('立即锁定', () => session.screen.value = .locked, id: 'lock-screen'),
    to(.power),
    to(.signin),
  ];

  List<Widget> themes() => [
    note('当前主题: ${prefs.theme}', emphasis: true, bottom: 10),
    _preview(showMenu: true),
    block(
      Wrap(
        spacing: 26,
        runSpacing: 12,
        children: [
          link('背景', () => open(.background), icon: .picture, bottom: 0),
          link('颜色', () => open(.colors), icon: .palette, bottom: 0),
          link('声音', () => open(.sound), icon: .volume, bottom: 0),
          link('鼠标光标', () => open(.mouse), icon: .pointer, bottom: 0),
        ],
      ),
    ),
    divider(),
    heading('更改主题', first: true),
    block(
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final theme in WindowsTheme.values)
            WinCommandButton(
              key: ValueKey(theme),
              style: .new(width: 150, height: math.max(124, 104 + scale * 22)),
              semanticLabel: theme.title,
              selected: prefs.theme == theme.title,
              onPressed: () => prefs.applyTheme(theme),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 86,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        WallpaperPicture(theme.wallpaper, fit: BoxFit.cover),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          width: 38,
                          height: 38,
                          child: Div(style: .new(bgColor: theme.accent)),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 8, 4, 0),
                    child: Text(theme.title, style: .new(maxLines: 1, textOverflow: .ellipsis)),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    to(.icons),
  ];
  List<Widget> icons() => [
    toggle('显示桌面图标', prefs.showIcons, (v) => change(() => prefs.showIcons = v), id: 'icons-visible'),
    heading('桌面图标'),
    for (final (text, on, apply) in <(String, bool, ValueChanged<bool>)>[
      ('计算机', prefs.showComputer, (v) => prefs.showComputer = v),
      ('用户的文件', prefs.showProfile, (v) => prefs.showProfile = v),
      ('回收站', prefs.showRecycle, (v) => prefs.showRecycle = v),
      ('网络', prefs.showNetwork, (v) => prefs.showNetwork = v),
    ])
      check(text, on, prefs.showIcons ? (v) => change(() => apply(v)) : null),
    slider(
      '图标大小',
      prefs.iconSize,
      prefs.showIcons ? (v) => change(() => prefs.iconSize = v) : null,
      min: 24,
      max: 72,
      step: 4,
    ),
    check('自动排列图标', prefs.autoArrange, (v) => change(() => prefs.autoArrange = v)),
    check('将图标与网格对齐', prefs.alignToGrid, prefs.autoArrange ? null : (v) => change(() => prefs.alignToGrid = v)),
    button(
      '还原默认值',
      () => change(() {
        prefs.showIcons = prefs.showComputer = prefs.showRecycle = prefs.alignToGrid = true;
        prefs.showNetwork = prefs.showProfile = prefs.autoArrange = false;
        prefs.iconSize = 32;
      }),
    ),
  ];
  List<Widget> start() => [
    _preview(showMenu: true),
    toggle('在“开始”菜单上显示更多磁贴', prefs.moreStartTiles, (v) => change(() => prefs.moreStartTiles = v), id: 'start-more'),
    toggle('在“开始”菜单中显示应用列表', prefs.showAppList, (v) => change(() => prefs.showAppList = v), id: 'start-apps'),
    toggle(
      '显示最常用的应用',
      prefs.showFrequent,
      prefs.trackUsage ? (v) => change(() => prefs.showFrequent = v) : null,
      id: 'start-frequent',
    ),
    toggle('使用全屏“开始”菜单', prefs.startFullScreen, (v) => change(() => prefs.startFullScreen = v), id: 'start-full'),
    toggle(
      '在“开始”菜单、任务栏和文件资源管理器的“快速访问”中显示最近打开的项',
      prefs.showRecent,
      (v) => change(() => prefs.showRecent = v),
      id: 'start-recent',
    ),
    link('预览“开始”菜单', () => session.show(.start)),
    heading('固定到“开始”屏幕'),
    for (final app in DeskApp.values.where((a) => a.shownInStart && prefs.installed(a)))
      check(app.title, prefs.pinnedStart.contains(app), (v) => prefs.pinTile(app, v), id: 'tile-${app.name}'),
  ];

  List<Widget> taskbar() => [
    toggle('锁定任务栏', prefs.lockTaskbar, (v) => change(() => prefs.lockTaskbar = v), id: 'lock-bar'),
    toggle('在桌面模式下自动隐藏任务栏', prefs.autoHideTaskbar, (v) => change(() => prefs.autoHideTaskbar = v), id: 'hide-bar'),
    toggle('使用小任务栏按钮', prefs.compactTaskbar, (v) => change(() => prefs.compactTaskbar = v), id: 'small-bar'),
    toggle('在任务栏上显示任务视图按钮', prefs.showTaskView, (v) => change(() => prefs.showTaskView = v), id: 'task-view'),
    toggle(
      '将鼠标移到任务栏末端的“显示桌面”按钮时，使用“速览”预览桌面',
      prefs.peekDesktop,
      (v) => change(() => prefs.peekDesktop = v),
      id: 'bar-peek',
    ),
    select<WinTaskbarEdge>(
      '任务栏在屏幕上的位置',
      prefs.taskbarEdge,
      const {.left: '靠左', .top: '顶部', .right: '靠右', .bottom: '底部'},
      (v) => change(() => prefs.taskbarEdge = v),
      id: 'bar-position',
    ),
    if (!prefs.lockTaskbar) note('拖动任务栏空白处可移动到屏幕的其他边缘。拖动任务栏内沿可调整大小。', weak: true),
    select<SearchButton>(
      '搜索',
      prefs.searchButton,
      const {.hidden: '隐藏', .icon: '显示搜索图标', .box: '显示搜索框'},
      (v) => change(() => prefs.searchButton = v),
      id: 'bar-search',
    ),
    heading('通知区域'),
    to(.tray),
    to(.notifications, label: '选择要接收的通知'),
    heading('固定到任务栏'),
    for (final app in DeskApp.values.where((a) => a.shownInStart && prefs.installed(a)))
      check(app.title, prefs.pinnedTasks.contains(app), (v) => prefs.pinTask(app, v), id: 'bar-${app.name}'),
  ];
  List<Widget> tray() => [
    for (final (title, value, apply, icon) in <(String, bool, ValueChanged<bool>, WinSymbol)>[
      ('时钟', prefs.showClock, (v) => prefs.showClock = v, .clock),
      ('音量', prefs.showVolume, (v) => prefs.showVolume = v, .volume),
      ('网络', prefs.showNetworkStatus, (v) => prefs.showNetworkStatus = v, .wifi),
      ('电源', prefs.showBattery, (v) => prefs.showBattery = v, .battery),
    ])
      row(
        WinIcon(icon, size: 21),
        Row(
          children: [
            Expanded(child: Text(title)),
            Div(
              semantics: .new(label: title),
              child: Switch(
                key: ValueKey('tray-$title'),
                label: value ? '开' : '关',
                value: value,
                onChanged: (v) => change(() => apply(v)),
              ),
            ),
          ],
        ),
        bottom: 26,
      ),
    to(.date),
    to(.taskbar),
  ];
}

/// 固定坐标缩放到预览矩形。小窗、系统大字体下也不让缩略标题溢出。
class const _AppearancePreview({
  required final DesktopPreferences prefs,
  required final DateTime now,
  required final bool locked,
  required final bool showMenu,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final dark = prefs.dark;
    final frame = Color(dark ? 0xff222222 : 0xffffffff);
    final ink = prefs.foreground;
    return RepaintBoundary(
      child: Div(
        style: .new(clipBehavior: .hardEdge),
        child: FittedBox(
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: 640,
              height: 360,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DesktopWallpaper(preferences: prefs, wallpaper: locked ? prefs.lockWallpaper : null),
                  if (locked) ...[
                    const Div(style: .new(bgColor: .new(0x44000000))),
                    Positioned(
                      left: 28,
                      bottom: 36,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ShellClock.time(now, hour24: prefs.hour24),
                            style: .new(color: const .new(0xffffffff), fontSize: 52, fontWeight: .w300),
                          ),
                          Text(ShellClock.longDate(now), style: .new(color: const .new(0xffffffff), fontSize: 19)),
                        ],
                      ),
                    ),
                  ] else ...[
                    if (!(showMenu && prefs.fullStart))
                      Positioned(
                        left: 224,
                        top: 34,
                        width: 350,
                        height: 232,
                        child: Div(
                          style: .new(
                            bgColor: frame,
                            border: .all(borderColor: prefs.accent),
                            boxShadow: const [
                              BoxShadow(color: Color(0x50000000), blurRadius: 16, offset: Offset(4, 5)),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Div(
                                style: .new(bgColor: prefs.accentOnWindows ? prefs.accent : frame),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  child: Row(
                                    children: [
                                      Text(
                                        '设置',
                                        style: .new(
                                          color: prefs.accentOnWindows ? const Color(0xffffffff) : ink,
                                          fontSize: 10,
                                        ),
                                      ),
                                      const Spacer(),
                                      for (final item in [WinSymbol.remove, WinSymbol.maximize, WinSymbol.close])
                                        Padding(
                                          padding: const EdgeInsets.only(left: 17),
                                          child: WinIcon(
                                            item,
                                            size: 8,
                                            color: prefs.accentOnWindows ? const Color(0xffffffff) : ink,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(26, 24, 26, 19),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Windows',
                                        style: .new(color: ink, fontWeight: .w300, fontSize: 18),
                                      ),
                                      for (final length in [225.0, 164.0, 207.0])
                                        Padding(
                                          padding: const EdgeInsets.only(top: 12),
                                          child: Div(
                                            style: .new(width: length, height: 6, bgColor: ink.withValues(alpha: .19)),
                                          ),
                                        ),
                                      const Spacer(),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Div(style: .new(width: 72, height: 22, bgColor: prefs.accent)),
                                          const SizedBox(width: 8),
                                          Div(style: .new(width: 72, height: 22, bgColor: ink.withValues(alpha: .16))),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    _ShellPreview(prefs: prefs, now: now, showMenu: showMenu),
                  ],
                  Div(
                    style: .new(border: .all(borderColor: ink.withValues(alpha: .17))),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
