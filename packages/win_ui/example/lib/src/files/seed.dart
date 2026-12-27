part of 'store.dart';

/// 可浏览的数据来自当前会话。磁盘余量是固定基线加上该盘的虚拟文件大小。
extension _SampleMedia on FileStore {
  void _seed() {
    const gb = 1024 * 1024 * 1024;
    final now = _clock();
    Entry add(
      Entry? parent,
      String name,
      FileKind kind, {
      String? icon,
      String? address,
      String? target,
      String text = '',
      bool protected = false,
      bool hidden = false,
      int bytes = 0,
      int total = 0,
      int used = 0,
      int? minutes,
    }) {
      final id = ++_next;
      final entry = Entry._(
        id,
        name,
        kind,
        null,
        now.subtract(Duration(minutes: minutes ?? (id * 1271) % 46570)),
        icon: icon,
        address: address,
        protected: protected,
        text: text,
        target: target,
        hidden: hidden,
        bytes: bytes == 0 ? utf8.encode(text).length : bytes,
        driveBytes: total,
        initialUsed: used,
      );
      _attach(entry, parent);
      return entry;
    }

    quick = add(null, '快速访问', .location, protected: true);
    computer = add(null, '此电脑', .location, icon: 'computer', protected: true);
    network = add(null, '网络', .location, icon: 'network', protected: true);
    recycle = add(null, '回收站', .location, icon: 'recycle', protected: true);
    system = add(computer, '本地磁盘 (C:)', .drive, address: 'C:', total: 256 * gb, used: 181 * gb, protected: true);
    data = add(computer, '数据 (D:)', .drive, address: 'D:', total: 512 * gb, used: 203 * gb, protected: true);
    add(system, 'PerfLogs', .folder, protected: true);
    final programs = add(system, 'Program Files', .folder, protected: true);
    add(system, 'Program Files (x86)', .folder, protected: true);
    add(system, 'ProgramData', .folder, protected: true, hidden: true);
    final users = add(system, '用户', .folder, address: 'Users', protected: true);
    profile = add(users, 'Windows', .folder, icon: 'user', protected: true);
    add(users, '公用', .folder, address: 'Public', protected: true);
    final windows = add(system, 'Windows', .folder, protected: true);
    final system32 = add(windows, 'System32', .folder, protected: true);
    add(windows, 'explorer.exe', .app, target: 'explorer', icon: 'explorer', protected: true, bytes: 4976384);
    add(system32, 'Taskmgr.exe', .app, target: 'tasks', icon: 'taskmanager', protected: true, bytes: 1567520);
    add(system32, 'notepad.exe', .app, target: 'notepad', icon: 'notepad', protected: true, bytes: 207872);
    add(system32, 'calc.exe', .app, target: 'calculator', icon: 'calculator', protected: true, bytes: 305152);
    add(system32, 'cmd.exe', .app, target: 'terminal', icon: 'terminal', protected: true, bytes: 289840);
    add(system32, 'drivers', .folder, protected: true);
    final edge = add(programs, 'Microsoft', .folder, protected: true);
    final browser = add(edge, 'Edge', .folder, protected: true);
    add(profile, 'AppData', .folder, protected: true, hidden: true);

    Entry special(String name, String address, String icon) =>
        add(profile, name, .folder, icon: icon, address: address, protected: true);
    desktop = special('桌面', 'Desktop', 'desktop');
    documents = special('文档', 'Documents', 'documents');
    downloads = special('下载', 'Downloads', 'downloads');
    pictures = special('图片', 'Pictures', 'pictures');
    music = special('音乐', 'Music', 'musicFolder');
    videos = special('视频', 'Videos', 'videos');
    objects = special('3D 对象', '3D Objects', 'objects3d');
    add(profile, '收藏夹', .folder, address: 'Favorites', protected: true);
    add(profile, '搜索', .folder, address: 'Searches', protected: true);
    _pinned.addAll([desktop, downloads, documents, pictures]);

    add(desktop, 'Microsoft Edge.lnk', .shortcut, icon: 'edge', target: 'edge', bytes: 2240);
    add(desktop, '项目资料', .folder);
    final guide = add(
      desktop,
      '使用说明.txt',
      .text,
      minutes: 18,
      text:
          'Windows 桌面使用说明\r\n\r\n'
          '双击“此电脑”浏览文件；右键桌面可以新建文件夹或打开个性化设置。\r\n'
          '开始菜单支持搜索应用和文件。按 Ctrl + Esc 可以打开开始菜单。\r\n\r\n'
          '文件资源管理器\r\n'
          '  Ctrl + N    打开新窗口\r\n'
          '  F2          重命名项目\r\n'
          '  Alt + D     编辑地址\r\n'
          '  Ctrl + Z    撤销上次文件操作\r\n\r\n'
          '任务管理器\r\n'
          '  在任务栏上右键打开任务管理器，查看本次会话运行的应用。\r\n\r\n'
          'Windows 控件\r\n'
          '  双击桌面上的“Windows 控件”，按中文或类名查找控件。不同示例可以并排打开。\r\n\r\n'
          '本桌面只使用示例数据，不会更改电脑上的真实文件、进程或设置。\r\n',
    );

    add(desktop, 'Windows 控件.lnk', .shortcut, icon: 'controls', target: 'controls', bytes: 1088);
    final archive = add(documents, '归档', .folder);
    final meetings = add(documents, '会议纪要', .folder);
    final design = add(documents, '设计资源', .folder);
    add(documents, '自定义 Office 模板', .folder);
    final todo = add(
      documents,
      '待办事项.txt',
      .text,
      minutes: 32,
      text: '本周待办\r\n\r\n□ 整理相册与旅行路线\r\n□ 备份项目文档\r\n□ 检查月度支出\r\n',
    );
    final monthly = add(
      documents,
      '家庭月度预算.xlsx',
      .sheet,
      minutes: 135,
      bytes: 17968,
      text: '分类\t预算\t实际\r\n饮食\t1800\t1620\r\n交通\t420\t375\r\n生活用品\t600\t540\r\n合计\t2820\t2535',
    );
    final plan = add(
      documents,
      '旅行计划.docx',
      .word,
      minutes: 411,
      bytes: 48250,
      text: '秋日旅行计划\r\n\r\n第一天  搭乘高铁抵达，沿江散步。\r\n第二天  参观历史博物馆和植物园。\r\n第三天  在老街品尝小吃，傍晚返程。',
    );
    add(documents, '项目演示.pptx', .slide, bytes: 3819240, text: '工作区设计\n\n01  使用场景\n02  交互流程\n03  评审与交付');
    add(documents, '阅读笔记.md', .text, text: '# 阅读笔记\r\n\r\n- 留意细节\r\n- 关注上下文和反馈\r\n');
    add(documents, 'desktop.ini', .text, hidden: true, text: '[.ShellClassInfo]\r\n');
    add(archive, '上季度数据.xlsx', .sheet, bytes: 40960, text: '月份\t订单\r\n7 月\t154\r\n8 月\t186\r\n9 月\t211');
    add(meetings, '周会记录.txt', .text, text: '一、检查本周计划。\r\n二、确定交付内容。\r\n三、下周一复盘。');
    add(design, '标注规范.txt', .text, text: '以逻辑像素为单位，窗口标题栏高 30，常规任务栏高 40。');
    add(design, '桌面背景.jpg', .image, target: 'assets/desktop.jpg', bytes: 341387);
    final manual = add(downloads, '用户手册.pdf', .pdf, bytes: 2841388, text: '快速入门\n\n打开开始菜单，输入应用名。按 Enter 启动。');
    final bundle = add(downloads, '示例素材.zip', .archive);
    add(bundle, '使用说明.txt', .text, text: '示例素材\r\n\r\n选择“全部提取”，把图标和说明文档保存到指定文件夹。');
    final icons = add(bundle, '图标', .folder);
    add(
      icons,
      '窗口.svg',
      .text,
      text: '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#0078d4" d="M2 3h20v18H2z"/><path fill="#fff" d="M4 8h16v11H4z"/></svg>',
    );
    add(icons, '目录.md', .text, text: '# 窗口图标\r\n\r\n- 格式：SVG\r\n- 画布：24 × 24\r\n- 主题色：#0078d4');
    _encodeArchive(bundle);
    add(downloads, '下载记录.txt', .text, text: '用户手册.pdf\r\n示例素材.zip\r\n');
    final wallpapers = add(pictures, '壁纸', .folder);
    final cameraRoll = add(pictures, '本机照片', .folder);
    add(pictures, '屏幕截图', .folder);
    final photo = add(wallpapers, 'Windows.jpg', .image, target: 'assets/desktop.jpg', bytes: 341387);
    add(wallpapers, '暮色山谷.jpg', .image, target: 'wallpaper:dusk', bytes: 584615);
    add(wallpapers, '海岸线.jpg', .image, target: 'wallpaper:ocean', bytes: 427809);
    add(music, '播放列表', .folder);
    captures = add(videos, '捕获', .folder);
    final work = add(data, '工作资料', .folder);
    final project = add(work, '桌面应用', .folder);
    add(project, 'README.md', .text, text: '# Windows 桌面\r\n\r\n使用 win_ui 构建多窗口工作区。');
    add(project, 'lib', .folder);
    add(project, 'test', .folder);
    add(project, 'pubspec.yaml', .text, text: 'name: desktop_example\r\npublish_to: none\r\n');
    add(data, '备份', .folder);
    add(data, '素材', .folder);
    add(data, '临时文件', .folder);
    final shared = add(network, 'DESKTOP', .folder, icon: 'computer', protected: true);
    add(shared, '共享文档', .folder, protected: true);

    // 任务管理器的“打开文件所在的位置”要指到可选中、可重新启动的映像，而不是一个空目录。
    final settings = add(windows, 'ImmersiveControlPanel', .folder, protected: true);
    add(settings, 'SystemSettings.exe', .app, target: 'settings', icon: 'settings', protected: true, bytes: 1067520);
    final edgeBin = add(browser, 'Application', .folder, protected: true);
    add(edgeBin, 'msedge.exe', .app, target: 'edge', icon: 'edge', protected: true, bytes: 4321792);
    final apps = add(programs, 'WindowsApps', .folder, protected: true);
    for (final (name, binary, target, icon, bytes) in const [
      ('Microsoft.WindowsCalculator', 'Calculator.exe', 'calculator', 'calculator', 412672),
      ('Microsoft.Windows.Photos', 'Photos.exe', 'photos', 'photos', 580608),
      ('WindowsCommunicationsApps', 'Calendar.exe', 'calendar', 'calendar', 830464),
      ('Project Files', 'ProjectFiles.exe', 'projects', 'docs', 387072),
      ('Windows Controls', 'WinControls.exe', 'controls', 'controls', 284672),
    ]) {
      final folder = add(apps, name, .folder, protected: true);
      final image = add(folder, binary, .app, target: target, icon: icon, protected: true, bytes: bytes);
      _programs[target] = (image: image, directory: folder);
    }
    card = add(null, '相机存储卡 (E:)', .drive, address: 'E:', total: 32 * gb, used: 7 * gb, protected: true)
      .._readOnly = true;
    add(card, 'IMG_0142.jpg', .image, target: 'wallpaper:dusk', protected: true, bytes: 584615);
    add(card, 'IMG_0143.jpg', .image, target: 'wallpaper:ocean', protected: true, bytes: 427809);
    for (final (name, id, minutes, bytes) in const [
      ('极光之夜', 'aurora', 128, 583102),
      ('沙丘', 'dunes', 725, 329124),
      ('靛蓝', 'indigo', 3560, 216351),
      ('峡湾晨曦', 'fjord', 9631, 410172),
      ('绯色丝绸', 'silk', 20582, 258103),
      ('流冰', 'glacier', 31891, 351967),
    ]) {
      add(cameraRoll, '$name.jpg', .image, target: 'wallpaper:$id', minutes: minutes, bytes: bytes);
    }
    add(system32, 'resmon.exe', .app, target: 'resources', icon: 'resmon', protected: true, bytes: 109568);
    _recent.addAll([guide, todo, monthly, plan, manual, photo]);
  }
}
