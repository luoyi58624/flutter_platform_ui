import 'package:win_example/src/desktop/wallpaper.dart' show WallpaperPicture;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 在受限工作区运行一套独立的窗口管理器。示例的最小化、贴靠、预览和桌面切换
/// 只影响放在此宿主内的窗口，不会操作外层桌面的窗口。
class const WorkspaceSample({super.key}) extends StatefulWidget {
  @override
  State<WorkspaceSample> createState() => _Workspace();
}

class _Workspace extends State<WorkspaceSample> {
  final _manager = WinWindowManager();
  bool _peek = false;
  int _next = 0;

  @override
  void initState() {
    super.initState();
    _manager.createWorkspace(name: '桌面 2', activate: false);
    _open();
    _open();
  }

  @override
  void dispose() {
    _manager.dispose();
    super.dispose();
  }

  void _open() {
    final n = ++_next;
    final photo = n.isEven;
    var note = '在这里输入内容。';
    _manager.open(
      id: n,
      title: '${photo ? '照片' : '便笺'} $n',
      icon: WinStockIcon(photo ? .pictures : .text),
      titleBar: const .new(buttonWidth: 32, height: 28),
      minimumSize: const .new(168, 90),
      position: Offset(photo ? 176 : 24, photo ? 65 : 21),
      size: const .new(281, 165),
      child: photo
          ? const SizedBox.expand(child: WallpaperPicture(.dusk, fit: .cover))
          : StatefulBuilder(
              builder: (_, update) => WinTextEditor(
                key: ValueKey('inner-note-$n'),
                value: note,
                onChanged: (text) => update(() => note = text),
                style: const .new(softWrap: true),
                fixedScrollbars: false,
              ),
            ),
    );
  }

  void _snap() {
    final active = _manager.active;
    if (active == null) return;
    final other = _manager.recent.where((w) => w != active && w.onCurrentWorkspace).firstOrNull;
    other?.arrange(.right);
    active.arrange(.left);
  }

  Widget _preview(BuildContext context, WinFlyoutState panel) => ListenableBuilder(
    listenable: _manager,
    builder: (context, _) => Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 5,
      children: [
        for (final w in _manager.windows.where((w) => w.onCurrentWorkspace))
          SizedBox(
            key: ObjectKey(w),
            height: 139,
            child: WinWindowPreview(
              window: w,
              selected: w.active,
              onPressed: () {
                panel.close();
                w.activate();
              },
              onClose: () {
                w.close();
                if (!_manager.windows.any((w) => w.onCurrentWorkspace)) panel.close();
              },
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 10,
    children: [
      ListenableBuilder(
        listenable: _manager,
        builder: (context, _) => DemoCommands([
          for (final (i, space) in _manager.workspaces.indexed)
            WinToggleButton(
              key: ValueKey('workspace-$i'),
              value: space.active,
              child: '桌面 ${i + 1}',
              onChanged: (_) => space.activate(),
            ),
          Button(key: const ValueKey('work-new'), onTap: (_) => _open(), child: '新建窗口'),
          Button(
            key: const ValueKey('work-pair'),
            disabled: _manager.active == null,
            onTap: (_) => _snap(),
            child: '并排显示',
          ),
          Checkbox.toggle(label: '速览', value: _peek, onChanged: (v) => setState(() => _peek = v)),
        ]),
      ),
      SizedBox(
        height: 313,
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            Expanded(
              child: WinWindowHost(
                key: const ValueKey('workspace-host'),
                manager: _manager,
                peek: _peek ? const .desktop() : null,
                background: const WallpaperPicture(.windows, fit: .cover),
              ),
            ),
            ListenableBuilder(
              listenable: _manager,
              builder: (context, _) {
                final windows = _manager.windows.where((w) => w.onCurrentWorkspace);
                return WinTaskbar(
                  compact: true,
                  leading: windows.isEmpty
                      ? null
                      : WinFlyout(
                          placement: .topStart,
                          width: 208,
                          padding: const .all(5),
                          builder: _preview,
                          trigger: (_, panel) => WinTaskButton(
                            key: const ValueKey('work-preview'),
                            label: '窗口预览',
                            onPressed: panel.toggle,
                            active: panel.isOpen,
                            child: const WinIcon(.taskView),
                          ),
                        ),
                  tasks: [
                    for (final w in windows)
                      WinTaskButton(
                        key: ValueKey('task-${w.id}'),
                        label: w.title,
                        active: w.active,
                        running: true,
                        onPressed: w.active ? w.minimize : w.activate,
                        child: w.icon!,
                      ),
                  ],
                  trailing: WinTaskButton(
                    key: const ValueKey('work-desktop'),
                    label: '显示桌面',
                    onPressed: _manager.toggleDesktop,
                    child: const WinIcon(.desktop),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      const Text('拖动内层标题栏到左右边缘贴靠。任务栏左侧可预览窗口，右侧可暂时显示桌面。'),
    ],
  );
}
