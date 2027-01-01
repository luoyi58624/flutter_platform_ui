part of 'pages.dart';

extension _SystemSettings on _Page {
  static const _timeouts = <int, String>{
    1: '1 分钟',
    2: '2 分钟',
    3: '3 分钟',
    5: '5 分钟',
    10: '10 分钟',
    15: '15 分钟',
    20: '20 分钟',
    25: '25 分钟',
    30: '30 分钟',
    45: '45 分钟',
    60: '1 小时',
    120: '2 小时',
    180: '3 小时',
    240: '4 小时',
    300: '5 小时',
    0: '从不',
  };

  List<Widget> power() => [
    heading('屏幕', first: true),
    select<int>(
      '在接通电源的情况下，经过以下时间后关闭',
      prefs.screenMinutes,
      _timeouts,
      (v) => change(() => prefs.screenMinutes = v),
      width: 180,
      id: 'screen-timeout',
      bottom: 24,
    ),
    heading('睡眠'),
    select<int>(
      '在接通电源的情况下，电脑在经过以下时间后进入睡眠状态',
      prefs.sleepMinutes,
      _timeouts,
      (v) => change(() => prefs.sleepMinutes = v),
      width: 180,
      id: 'sleep-timeout',
      bottom: 24,
    ),
    if (prefs.sleepMinutes > 0 && prefs.screenMinutes > prefs.sleepMinutes)
      note('睡眠时间短于关闭屏幕的时间，电脑将直接进入睡眠状态。', weak: true),
    to(.battery, label: '电池节电模式'),
    link('立即进入睡眠状态', () => session.screen.value = .asleep),
  ];

  List<Widget> battery() => [
    row(WinIcon(.battery, size: 54, color: accent), const Text('86%', style: .new(fontSize: 36, fontWeight: .w300))),
    block(
      Progress(
        max: 1,
        value: .86,
        color: accent,
        style: .new(height: 6, border: .all(borderWidth: 0)),
      ),
    ),
    note('已接通电源，正在充电', weak: true),
    heading('节电模式'),
    note('如果电池电量不足，可以通过限制部分通知和降低屏幕亮度来延长电池使用时间。'),
    toggle('节电模式', prefs.saver, (v) => change(() => prefs.saver = v), id: 'battery-saver'),
    check('在节电模式下降低屏幕亮度', prefs.dimOnSaver, (v) => change(() => prefs.dimOnSaver = v)),
    check('在任务栏上显示电量图标', prefs.showBattery, (v) => change(() => prefs.showBattery = v)),
    heading('电池使用情况'),
    link('查看应用历史记录', () => session.launch(.tasks, page: 'history')),
    to(.power),
  ];

  Widget _drive(Entry entry) {
    final used = entry.driveBytes - entry.freeBytes;
    return block(
      group([
        note(entry.name, emphasis: true, bottom: 9),
        Progress(
          max: 1,
          value: used / entry.driveBytes,
          color: entry.freeBytes < entry.driveBytes * .1 ? const Color(0xffcc271c) : accent,
          style: .new(height: 10, border: .all(borderWidth: 0)),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text('${FileStore.formatBytes(used)} 已使用', style: .new(color: muted)),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text('${FileStore.formatBytes(entry.freeBytes)} 可用', style: .new(color: muted)),
            ),
          ],
        ),
        link('在文件资源管理器中打开', () => session.openEntry(entry), bottom: 0),
      ]),
    );
  }

  List<Widget> storage() => [
    note('存储感知可通过清除回收站中的旧文件来自动释放空间。', bottom: 10),
    toggle(
      '',
      device.savingStorage,
      (v) => device.change(() => device.savingStorage = v),
      id: 'storage-sense',
      bottom: 8,
    ),
    link('配置存储感知或立即运行', () => expand('clean')),
    if (expanded == 'clean') ...[
      select<int>('删除回收站中超过以下时长的文件', device.cleanupDays, const {
        1: '1 天',
        14: '14 天',
        30: '30 天',
        60: '60 天',
      }, (v) => device.change(() => device.cleanupDays = v)),
      button('立即清理', () async {
        final items = device.expired(files);
        if (items.isEmpty) {
          local(() => result = '没有可清理的旧文件。');
          return;
        }
        if (!await confirm('清理回收站', '要永久删除回收站中超过 ${device.cleanupDays} 天的 ${items.length} 个虚拟项目吗？', accept: '清理') ||
            !mounted) {
          return;
        }
        files.purge(items);
        local(() => result = '已清理 ${items.length} 个项目。');
      }),
      if (result != null) note(result!, weak: true),
    ],
    for (final disk in files.drives) _drive(disk),
    heading('存储使用情况'),
    for (final folder in [files.documents, files.pictures, files.downloads, files.videos, files.desktop, files.recycle])
      action(
        folder.name,
        ShellIcon.entry(folder, size: 27),
        () => session.openEntry(folder),
        subtitle: FileStore.formatBytes(folder.bytes),
      ),
    to(.apps),
  ];

  List<Widget> tablet() => [
    heading('平板模式', first: true),
    note('在平板电脑模式下，开始菜单会占用整个工作区，新打开的窗口将自动最大化。'),
    toggle('使用平板模式', prefs.tabletMode, (on) => change(() => prefs.tabletMode = on), id: 'tablet-mode'),
    button('打开开始菜单', () => session.show(.start)),
    to(.taskbar),
    to(.start, label: '更改“开始”菜单的外观'),
  ];
  List<Widget> multitask() => [
    heading('贴靠窗口', first: true),
    toggle('将窗口拖动到屏幕边缘或角落时自动排列窗口', prefs.snapping, (v) => change(() => prefs.snapping = v), id: 'window-snap'),
    check(
      '当我贴靠一个窗口时，显示可在其旁边贴靠的内容',
      prefs.snapAssist,
      prefs.snapping ? (v) => change(() => prefs.snapAssist = v) : null,
      id: 'snap-assist',
    ),
    note('拖动标题栏到屏幕左侧或右侧可并排显示两个窗口，拖到顶部可最大化窗口。', weak: true),
    heading('任务视图'),
    check('在任务栏中显示任务视图按钮', prefs.showTaskView, (v) => change(() => prefs.showTaskView = v)),
    button('打开任务视图', () => session.show(.taskView)),
    heading('虚拟桌面'),
    select<bool>(
      '在任务栏上，显示打开的窗口',
      prefs.showAllDesktopTasks,
      const {false: '仅我正在使用的桌面', true: '所有桌面'},
      (v) => change(() => prefs.showAllDesktopTasks = v),
      id: 'taskbar-workspaces',
    ),
    select<bool>(
      '按 Alt + Tab 组合键显示打开的窗口',
      prefs.switchAllDesktopWindows,
      const {false: '仅我正在使用的桌面', true: '所有桌面'},
      (v) => change(() => prefs.switchAllDesktopWindows = v),
      id: 'switcher-workspaces',
    ),
    note('如快捷键由宿主系统保留，可按 Ctrl + F6 切换应用，或在任务视图中新建、重命名和移动桌面。', weak: true),
  ];

  List<Widget> project() {
    final connected = device.project && device.connected(.display);
    return [
      note('将设备连接到此电脑时，可在这里查看投影预览。'),
      row(
        const WinIcon(.projection, size: 35),
        group([Text(device.name), Text(connected ? '已连接到客厅显示器' : '未连接', style: .new(color: muted))]),
      ),
      if (prefs.network == null)
        to(.wifi, label: '打开 WLAN 并连接网络')
      else ...[
        button(connected ? '断开连接' : '连接到客厅显示器', () {
          if (!connected) device.pair(.display, true);
          device.connect(.display, !connected);
          if (!connected) device.change(() => device.project = true);
        }),
        if (connected)
          block(
            Div(
              style: .new(aspectRatio: 16 / 9, width: '100%'),
              child: DesktopWallpaper(preferences: prefs),
            ),
          ),
      ],
      note('此处只模拟无线显示器，不会向外部屏幕传输桌面内容。', weak: true),
      to(.display),
    ];
  }

  List<Widget> share() => [
    heading('附近共享', first: true),
    note('使用蓝牙或 WLAN 在附近的设备之间共享文档。示例只在虚拟文件夹之间复制内容。'),
    toggle('附近共享', device.nearbySharing, (on) => device.change(() => device.nearbySharing = on)),
    select<bool>('我可以从以下设备共享或接收内容', device.onlyMyDevices, const {
      true: '仅我的设备',
      false: '附近的所有人',
    }, device.nearbySharing ? (v) => device.change(() => device.onlyMyDevices = v) : null),
    note('将我收到的文件保存到', bottom: 5),
    note((device.receiveFolder ?? files.downloads).path, weak: true, bottom: 8),
    select<Entry>(
      '',
      device.receiveFolder ?? files.downloads,
      {for (final item in files.favorites) item: item.name},
      (f) => device.change(() => device.receiveFolder = f),
      id: 'receive-folder',
    ),
    button(
      '接收示例文档',
      device.nearbySharing && (prefs.bluetooth || prefs.network != null)
          ? () {
              final target = device.receiveFolder ?? files.downloads;
              final sample = files.documents.descendants.where((e) => e.kind == .text).firstOrNull;
              if (sample == null) {
                session.notice('附近共享', '没有可用的示例文档。', source: .settings);
                return;
              }
              final incoming = session.attempt(() => files.transfer([sample], target, move: false));
              if (incoming != null) session.launch(.explorer, file: incoming.single, newWindow: true);
            }
          : null,
    ),
    if (!prefs.bluetooth && prefs.network == null) to(.bluetooth, label: '打开蓝牙或 WLAN'),
    to(.phone),
  ];

  List<Widget> clipboard() {
    final history = files.clipboardHistory;
    return [
      heading('剪贴板历史记录', first: true),
      note('按 Win + V 查看多次复制的文件。如果快捷键由系统接管，也可以按 Ctrl + Alt + V。'),
      toggle('剪贴板历史记录', files.historyEnabled, (v) => files.historyEnabled = v, id: 'clipboard-history'),
      button('打开剪贴板', () => session.show(.clipboard)),
      if (files.historyEnabled)
        if (history.isEmpty)
          note('暂无历史记录。在文件资源管理器中复制一个文件试试。', weak: true)
        else
          for (final batch in history)
            action(
              batch.map((e) => e.name).join('、'),
              ShellIcon.entry(batch.first, size: 26),
              () => files.copy(batch),
              subtitle: '${batch.length} 个项目',
              trailing: const WinIcon(.copy),
            ),
      heading('清除剪贴板数据'),
      note('清除示例桌面中除固定项外的剪贴板数据，不访问电脑的剪贴板。关闭历史记录会移除所有固定项。'),
      button(
        '清除',
        files.clipboard.isEmpty && !files.clips.canClear
            ? null
            : () => files.clearClipboard(includeHistory: true, keepPinned: true),
      ),
      button('打开文件资源管理器', () => session.launch(.explorer)),
    ];
  }

  List<Widget> remote() => [
    note('远程桌面可让你从其他设备访问这台电脑。'),
    heading('启用远程桌面'),
    toggle('', false, null, id: 'remote-desktop'),
    note('此桌面在应用内运行，没有实际的远程登录服务。可以在“网络”中查看示例共享位置。', weak: true),
    heading('如何连接到这台电脑'),
    info({'电脑名称': device.name, '网络': prefs.network ?? '未连接'}),
    button('浏览网络位置', () => session.openEntry(files.network)),
    to(.network),
  ];

  List<Widget> about() => [
    row(
      WinIcon(.shield, size: 28, color: accent),
      WinHyperlink('查看 Windows 安全中心中的详细信息', onPressed: () => open(.security)),
    ),
    divider(),
    heading('设备规格', first: true),
    info({
      '设备名称': device.name,
      '处理器': VirtualDevice.cpu,
      '机带 RAM': '16.0 GB (15.8 GB 可用)',
      '系统类型': '64 位操作系统，基于 x64 的处理器',
      '笔和触控': '没有可用于此显示器的笔或触控输入',
    }),
    button('重命名这台电脑', () async {
      final newName = await ask(
        '重命名你的电脑',
        '设备名称最多为 15 个字符，可使用字母、数字和连字符。',
        value: device.name,
        validate: (text) {
          if (!RegExp(r'^(?=.*[a-zA-Z])[a-zA-Z0-9-]{1,15}$').hasMatch(text) ||
              text.startsWith('-') ||
              text.endsWith('-')) {
            return '请输入有效的电脑名称。';
          }
          return null;
        },
      );
      if (newName != null && mounted) device.change(() => device.name = newName.toUpperCase());
    }, id: 'rename-device'),
    divider(),
    heading('Windows 规格', first: true),
    info({
      '版本': prefs.win7 ? 'Windows 7 外观' : 'Windows 10 专业版',
      '版本号': '22H2',
      '操作系统内部版本': device.version,
      '体验': 'win_ui 示例桌面',
    }),
    to(.update),
    to(.recovery),
    note('以上为会话中的示例数据，不读取宿主机的产品 ID、序列号或硬件信息。', weak: true),
  ];
}
