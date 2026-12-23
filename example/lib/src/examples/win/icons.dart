part of 'index.dart';

// 桌面和磁贴使用独立的高清资源，避免放大右键菜单的缩略图。
enum _Entry {
  computer('此电脑', 'computer.png'),
  folder('文件资源管理器', 'explorer.png', caption: '资源管理器'),
  network('网络', 'network.png'),
  display('控制面板', 'control_panel.png'),
  recycle('回收站', 'recycle.png'),

  browser('Google Chrome', 'chrome.png', shortcut: true),
  terminal('终端', 'terminal.png', shortcut: true),
  git('Git Bash', 'git.png', shortcut: true),
  mobaxterm('MobaXterm', 'mobaxterm.png', shortcut: true),
  webstorm('WebStorm', 'webstorm.png', shortcut: true),

  code('Visual Studio Code', 'vscode.png', shortcut: true, caption: 'VS Code'),
  studio('Visual Studio', 'visual_studio.png', shortcut: true),
  flutter(
    'el_example',
    '<path fill="#53c5fa" d="M1 25L24 2h15L9 33zM14 37l13-13h15L22 45z"/>'
        '<path fill="#07599c" d="M15 37l8-8 17 17H24z"/><path fill="#129cdd" d="M15 37l8-8 7 7-8 8z"/>',
    shortcut: true,
  ),
  wallpaper('风景.png', 'assets/desktop.jpg'),
  document('说明.txt', 'document.png'),

  edge('Microsoft Edge', 'edge.png'),
  github('GitHub', 'github.png'),
  store('Microsoft Store', 'store.png'),
  notepad('记事本', 'notepad.png'),
  calculator('计算器', 'calculator.png'),
  settings('设置', 'settings.png'),
  manager('任务管理器', 'taskmanager.png'),
  defender('Windows 安全中心', 'defender.png'),
  mail('邮件', 'mail.png'),
  photos('照片', 'photos.png'),
  calendar('日历', 'calendar.png'),
  camera('相机', 'camera.png'),
  xbox('Xbox', 'xbox.png'),
  word('Word', 'winWord.png'),
  excel('Excel', 'excel.png'),
  powerpoint('PowerPoint', 'powerpoint.png'),
  user('用户', 'user.png'),
  downloads('下载', 'down.png'),
  docs('文档', 'docs.png'),
  pictures('图片', 'pics.png'),
  music('音乐', 'music.png'),
  videos('视频', 'vid.png');

  static const desktop = [
    computer,
    folder,
    network,
    display,
    recycle,
    browser,
    terminal,
    git,
    mobaxterm,
    webstorm,
    code,
    studio,
    flutter,
  ];

  const _Entry(this.title, this.source, {this.shortcut = false, String? caption}) : caption = caption ?? title;
  final String title;
  final String caption;
  final String source;
  final bool shortcut;

  Widget icon(double size) {
    if (this == wallpaper) {
      return ElView(
        style: ElStyle(width: size, height: size, alignment: .center),
        child: ElView(
          style: ElStyle(
            width: size * .92,
            height: size * .55,
            bgColor: const Color(0xffffffff),
            padding: const EdgeInsets.all(1),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 2, offset: Offset(1, 1))],
          ),
          child: ElImageView(source, width: size, height: size, fit: BoxFit.cover),
        ),
      );
    }
    return source.endsWith('.png')
        ? ElImageView('assets/desktop/$source', width: size, height: size, fit: BoxFit.contain)
        : ElIcon.svg('<svg viewBox="0 0 48 48">$source</svg>', size: size);
  }
}

Widget _glyph(String path, [double size = 16]) => ElIcon.svg(
  '<svg viewBox="0 0 24 24"><path fill="none" stroke="white" stroke-width="1.6" d="$path"/></svg>',
  size: size,
);
