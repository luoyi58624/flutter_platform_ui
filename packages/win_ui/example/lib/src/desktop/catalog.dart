import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../files/store.dart';

/// 应用目录是开始菜单、运行、搜索、桌面快捷方式及任务管理器的共同入口。
enum DeskApp {
  explorer('文件资源管理器', 'explorer', 'explorer.exe', 'W', '文件 资源 电脑 我的电脑 此电脑 wenjian'),
  settings('设置', 'settings', 'SystemSettings.exe', 'S', '系统 个性化 主题 显示 shezhi settings ms-settings:'),
  tasks('任务管理器', 'taskmanager', 'Taskmgr.exe', 'R', '进程 性能 服务 任务 renwu task manager'),
  edge('Microsoft Edge', 'edge', 'msedge.exe', 'M', '浏览器 internet edge liulanqi'),
  notepad('记事本', 'notepad', 'notepad.exe', 'J', '文本 编辑器 jishiben text'),
  calculator('计算器', 'calculator', 'Calculator.exe', 'J', '计算 calc jisuanqi'),
  calendar('日历', 'calendar', 'Calendar.exe', 'R', '日期 时间 rili calendar'),
  photos('照片', 'photos', 'Photos.exe', 'Z', '相册 图片 zhaopian photo'),
  terminal('命令提示符', 'terminal', 'cmd.exe', 'M', '终端 命令行 mingling cmd terminal'),
  projects('项目资料库', 'docs', 'ProjectFiles.exe', 'X', '收藏 项目 文档 xiangmu'),
  run('运行', 'run', 'Run.exe', 'Y', '运行 打开 yunxing run'),
  resources('资源监视器', 'resmon', 'resmon.exe', 'Z', '性能 进程 系统监视 CPU 内存 磁盘 网络 资源 ziyuan resource monitor');

  const DeskApp(this.title, this.asset, this.process, this.group, this.keywords);
  final String title, asset, process, group, keywords;

  bool get multiple => this == explorer || this == notepad || this == photos || this == terminal;
  bool get shownInStart => this != run;

  Size get initialSize => switch (this) {
    explorer => const Size(1100, 650),
    settings => const Size(1040, 720),
    tasks => const Size(889, 617),
    resources => const Size(790, 594),
    notepad => const Size(760, 530),
    calculator => const Size(344, 540),
    calendar => const Size(900, 620),
    terminal => const Size(790, 460),
    photos => const Size(940, 640),
    run => const Size(404, 208),
    _ => const Size(1020, 666),
  };

  Size get minimumSize => switch (this) {
    run => initialSize,
    calculator => const Size(310, 420),
    notepad || terminal => const Size(320, 190),
    tasks => const Size(350, 260),
    settings => const Size(370, 330),
    explorer => const Size(340, 245),
    _ => const Size(330, 270),
  };

  /// 精确应用名先于前缀与关键词；中文、拼音和进程名均可搜索。
  int score(String query) {
    final value = query.toLowerCase().trim();
    final aliases = [title.toLowerCase(), name, process.toLowerCase(), process.split('.').first.toLowerCase()];
    if (aliases.contains(value)) return 0;
    if (aliases.any((item) => item.startsWith(value))) return 1;
    if (aliases.any((item) => item.contains(value))) return 2;
    if (keywords.split(' ').any((item) => item.toLowerCase().startsWith(value))) return 3;
    return -1;
  }

  static List<DeskApp> search(String query) {
    final results = values.where((app) => app.score(query) >= 0).toList();
    results.sort((a, b) {
      final order = a.score(query).compareTo(b.score(query));
      return order != 0 ? order : a.index.compareTo(b.index);
    });
    return results;
  }

  Widget icon([double size = 24]) => ShellIcon(asset, size: size);
}

/// 任务栏和资源管理器复用相同资源；文件夹与未关联文件用独立矢量图绘制。
class const ShellIcon(
  final String? asset, {
  super.key,
  final double size = 20,
  final bool shortcut = false,
  final WinSymbol? symbol,
  final Color? color,
}) extends StatelessWidget {
  factory ShellIcon.entry(Entry entry, {double size = 16}) {
    final icon =
        entry.icon ??
        switch (entry.kind) {
          .image => 'photos',
          .sheet => 'excel',
          .slide => 'powerpoint',
          .word => 'winWord',
          .folder => entry.children.isEmpty ? 'folder' : 'folderFull',
          .drive => entry.address == 'C:' ? 'systemDrive' : 'drive',
          .archive => 'archive',
          .text => 'text',
          .location => 'favorite',
          .pdf => 'pdf',
          _ => 'document',
        };
    return ShellIcon(icon, size: size, shortcut: entry.kind == .shortcut);
  }

  @override
  Widget build(BuildContext context) {
    final glyph = symbol;
    final icon = glyph != null
        ? Center(
            child: WinIcon(glyph, size: size, color: color),
          )
        : switch (asset) {
            'folder' => WinStockIcon(.folder, size: size),
            'folderFull' => WinStockIcon(.folderFull, size: size),
            'desktop' => WinStockIcon(.desktop, size: size),
            'objects3d' => WinStockIcon(.objects3D, size: size),
            'downloads' => WinStockIcon(.downloads, size: size),
            'documents' => WinStockIcon(.documents, size: size),
            'pictures' => WinStockIcon(.pictures, size: size),
            'musicFolder' => WinStockIcon(.music, size: size),
            'videos' => WinStockIcon(.videos, size: size),
            'archive' => WinStockIcon(.archive, size: size),
            'drive' => WinStockIcon(.drive, size: size),
            'systemDrive' => WinStockIcon(.systemDrive, size: size),
            'text' => WinStockIcon(.text, size: size),
            'favorite' => WinStockIcon(.favorite, size: size),
            'pdf' => WinStockIcon(.pdf, size: size),
            'run' => WinStockIcon(.run, size: size),
            'resmon' => WinStockIcon(.resourceMonitor, size: size),
            null => const SizedBox.shrink(),
            _ => Image.asset(
              'assets/icons/$asset.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              gaplessPlayback: true,
            ),
          };
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          icon,
          if (shortcut)
            Positioned(
              left: 0,
              bottom: 0,
              width: size * .42,
              height: size * .42,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xfffafafa),
                  border: Border.all(color: const Color(0xff888888), width: .6),
                ),
                child: Center(
                  child: Transform.rotate(
                    angle: -.785398,
                    child: WinIcon(.forward, size: size * .34, color: const Color(0xff356cb4)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
