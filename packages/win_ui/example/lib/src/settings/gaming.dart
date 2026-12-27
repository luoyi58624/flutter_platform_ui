part of 'pages.dart';

extension _GameSettings on _Page {
  List<Widget> gamebar() => [
    note('使用 Xbox Game Bar 捕获示例桌面、调节音量和查看当前的性能数据。'),
    toggle('启用 Xbox Game Bar', prefs.gameBar, (v) => change(() => prefs.gameBar = v), id: 'game-bar'),
    button('打开 Xbox Game Bar', prefs.gameBar ? () => session.show(.game) : null, id: 'open-game-bar'),
    heading('键盘快捷方式'),
    note('有些 Windows 徽标键组合会被电脑上的系统接管。可在此示例内改用以下组合键。', weak: true),
    info(const {'打开或关闭游戏栏': 'Ctrl + Shift + G', '获取屏幕截图': 'Ctrl + Shift + F12', '退出游戏栏': 'Esc'}),
    to(.captures, label: '选择捕获区域和保存位置'),
  ];

  Future<void> _capturePath() async {
    final folder = await VirtualFileDialog.folder(context, start: device.captureLocation(files), title: '选择捕获文件夹');
    if (folder == null || !mounted) return;
    if (!folder.writable || !files.available(folder)) {
      await message('无法更改捕获位置', '请选择本桌面中的可写文件夹。');
      return;
    }
    device.change(() => device.captureFolder = folder);
  }

  List<Widget> captures() {
    final location = device.captureLocation(files);
    final valid = files.available(location) && location.writable;
    final count = location.children.where((f) => f.png != null).length;
    return [
      heading('捕获位置', first: true),
      note('将屏幕截图保存到'),
      row(
        ShellIcon.entry(location, size: 36),
        group([
          Text(location.path, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (valid) Text('$count 张屏幕截图', style: TextStyle(color: muted)),
        ]),
      ),
      if (!valid) block(const WinInfoBar('位置已移除或不可写，请更改捕获位置。', severity: .warning)),
      button(
        '打开文件夹',
        valid ? () => session.launch(.explorer, file: location, newWindow: true) : null,
        id: 'open-captures',
      ),
      link('更改捕获位置', _capturePath),
      heading('屏幕截图'),
      option(
        '活动窗口',
        device.captureWindow,
        () => device.change(() => device.captureWindow = true),
        subtitle: '包含标题栏，但不包含其他窗口或游戏栏。',
      ),
      option(
        '整个示例桌面',
        !device.captureWindow,
        () => device.change(() => device.captureWindow = false),
        subtitle: '包含桌面和任务栏。不会捕获其他程序或宿主屏幕。',
      ),
      check(
        '在捕获中包含鼠标指针',
        device.capturePointer,
        (v) => device.change(() => device.capturePointer = v),
        id: 'capture-pointer',
      ),
      note('图片以 PNG 格式保存在虚拟磁盘中，关闭示例程序时清除。', weak: true),
      if (!prefs.gameBar)
        to(.gamebar, label: '在 Xbox Game Bar 设置中启用捕获')
      else
        button('打开 Xbox Game Bar', () => session.show(.game), id: 'open-game-bar'),
    ];
  }

  List<Widget> game() => [
    note('开启游戏模式后，示例桌面会降低模拟后台程序的资源占用，避免通知横幅打断当前窗口。'),
    toggle('游戏模式', prefs.gameMode, (v) {
      change(() => prefs.gameMode = v);
      if (v) session.toast.value = null;
    }, id: 'game-mode'),
    note('新通知仍保留在操作中心。此设置不会更改电脑的实际性能或进程优先级。', weak: true),
    link('查看任务管理器', () => session.launch(.tasks, page: 'processes')),
    to(.notifications, label: '选择通知和操作'),
  ];
}
