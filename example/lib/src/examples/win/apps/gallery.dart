part of '../index.dart';

/// 用当前 base_widgets 组件构建展厅，演示区与窗口共享真实的焦点、弹层和手势。
class _Gallery extends StatefulWidget {
  const _Gallery();
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _progress = 60;
  int _count = 0;
  String _choice = '蓝色';
  static const _colors = {'蓝色': _blue, '绿色': Color(0xff10893e), '紫色': Color(0xff744da9)};
  @override
  Widget build(BuildContext context) {
    final color = _colors[_choice]!;
    return Scroll(
      builder: (context, viewport) => Padding(padding: const .all(16), child: viewport),
      spacing: 12,
      children: [
        Div(
          style: Style(padding: const EdgeInsets.all(18), bgColor: color),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              _label('base_widgets   /   组件展厅', size: 22, color: const Color(0xffffffff), bold: true, lines: 2),
              _label('Windows · Flutter', color: const Color(0xffe1f1ff)),
            ],
          ),
        ),
        _label('Div   按钮与键盘焦点', bold: true),
        Row(
          spacing: 8,
          children: [
            _action('点击  $_count', () => setState(() => _count++), active: true, key: const ValueKey('gallery-count')),
            _action('重置', () => setState(() => _count = 0)),
          ],
        ),
        _label('Progress   进度', bold: true),
        Progress(
          value: _progress.toDouble(),
          color: color,
          trackColor: _paper,
          strokeWidth: 6,
          style: const Style(height: 8),
        ),
        Row(
          spacing: 10,
          children: [
            _action('−', () => setState(() => _progress = math.max(0, _progress - 10))),
            _label('$_progress%'),
            _action('+', () => setState(() => _progress = math.min(100, _progress + 10))),
          ],
        ),
        _label('ContextMenu   右键菜单', bold: true),
        ContextMenu(
          style: PlatformMenuStyle.resolve(),
          itemStyleBuilder: PlatformMenuStyle.itemStyle,
          backIcon: ComponentProvider.of(context).icons.back,
          menus: [
            MenuItem(
              title: '主题色',
              children: [
                for (final name in _colors.keys) MenuItem(title: name, onPressed: () => setState(() => _choice = name)),
              ],
            ),
            MenuItem(title: '进度归零', onPressed: () => setState(() => _progress = 0)),
          ],
          child: Div(
            style: const Style(height: 72, alignment: .center, bgColor: _paper),
            child: _label('在此处右键切换主题色', color: color),
          ),
        ),
        _label('Image   应用图标', bold: true),
        Wrap(spacing: 16, runSpacing: 12, children: [for (final entry in _Entry.desktop) entry.icon(32)]),
      ],
    );
  }
}

/// 浏览器和项目入口只在本地页面间导航。
class _LibraryPage extends StatefulWidget {
  const _LibraryPage(this.entry, this.apps);
  final _Entry entry;
  final _Programs apps;
  @override
  State<_LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<_LibraryPage> {
  late bool _project = widget.entry == _Entry.github;
  @override
  Widget build(BuildContext context) => _workspace(
    [
      _action('新标签页', () => setState(() => _project = false), active: !_project),
      _action('base_widgets', () => setState(() => _project = true), active: _project),
      _action('组件展厅', () => widget.apps.open(.flutter)),
    ],
    _project
        ? Scroll(
            children: [
              _heading('base_widgets  /  example', detail: 'Flutter  ·  Windows 桌面示例'),
              for (final (file, app) in const [
                ('main.dart', _Entry.code),
                ('README.md', _Entry.document),
                ('assets/desktop.jpg', _Entry.wallpaper),
              ])
                _appRow(app, () => widget.apps.open(app), subtitle: file),
              _heading('README.md', detail: '双击桌面图标打开应用。拖动标题栏至屏幕边缘分屏，双击还原。打开商店的百万列表，滚动后最小化再恢复。'),
            ],
          )
        : Scroll(
            builder: (context, viewport) => Padding(padding: const .all(18), child: viewport),
            children: [
              Div(
                style: const Style(height: 104, alignment: .center),
                child: widget.entry.icon(66),
              ),
              _heading('常用页面', detail: '本地收藏夹'),
              for (final app in const [_Entry.github, _Entry.store, _Entry.flutter, _Entry.docs])
                _appRow(app, () => app == _Entry.github ? setState(() => _project = true) : widget.apps.open(app)),
            ],
          ),
  );
}

class _Activity extends StatelessWidget {
  const _Activity(this.entry, this.apps);
  final _Entry entry;
  final _Programs apps;
  @override
  Widget build(BuildContext context) {
    if (entry == _Entry.defender) {
      return Scroll(
        children: [
          _heading('应用权限', detail: '此页面仅列出示例桌面使用的权限，无法检测系统安全状态。'),
          for (final (name, detail) in const [
            ('文件', '文档仅在内存中编辑，不写入系统目录。'),
            ('网络', '浏览器、邮件与应用商店使用离线内容。'),
            ('摄像头', '相机使用示例图片，不采集设备画面。'),
          ])
            _heading(name, detail: detail),
          _appRow(.manager, () => apps.open(.manager), subtitle: '查看正在运行的应用'),
        ],
      );
    }
    return ListenableBuilder(
      listenable: apps.windows,
      builder: (context, _) => Scroll(
        children: [
          _heading('最近启动', detail: '当前会话的应用库'),
          for (final w in apps.windows.windows.toList().reversed)
            if (w.id != entry) _appRow(w.id as _Entry, w.activate, subtitle: w.minimized ? '已最小化' : '正在运行'),
          _heading('发现'),
          for (final app in const [_Entry.store, _Entry.flutter, _Entry.photos, _Entry.calculator])
            _appRow(app, () => apps.open(app)),
        ],
      ),
    );
  }
}
