import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, Tooltip;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

part 'chrome.dart';
part 'panels.dart';
part 'preview.dart';
part 'split.dart';

enum _Dock { left, right, bottom }

/// 同组共用一块位置和一份尺寸，底部入口放在左工具栏下方。
enum _Tool {
  project(.left, 'Project', .folder),
  commit(.left, 'Commit', .commit),
  pulls(.left, 'Pull Requests', .pull),
  run(.bottom, 'Run', .play),
  problems(.bottom, 'Problems', .alert),
  terminal(.bottom, 'Terminal', .terminal),
  git(.bottom, 'Git', .branch),
  notifications(.right, 'Notifications', .bell),
  devices(.right, 'Device Manager', .phone),
  structure(.right, 'Structure', .tree),
  bookmarks(.right, 'Bookmarks', .bookmark);

  const _Tool(this.dock, this.title, this.icon);
  final _Dock dock;
  final String title;
  final _Glyph icon;
}

/// 可独立开合、拖动的 IDE 工具窗。文件与命令输出仅为本地预览。
class IdePanelPage extends StatefulWidget {
  const IdePanelPage({super.key});

  @override
  State<IdePanelPage> createState() => _IdePanelPageState();
}

class _IdePanelPageState extends State<IdePanelPage> {
  static const _initial = <_Dock, _Tool>{.left: .project, .right: .notifications, .bottom: .terminal};
  final _open = {..._initial};
  Map<_Dock, _Tool> _saved = _initial;
  _Dock _side = .left;
  _Tool? _active = .notifications;
  _File _file = .scaffold;
  int _session = 1;
  bool _cleared = false;

  /// 同一按钮再次点击收起；切换组内工具时保留该方向的分割位置。
  void _toggle(_Tool tool, {required bool compact, required bool close}) => setState(() {
    final dock = tool.dock;
    if (dock != .bottom) {
      _side = dock;
      if (compact) _open.remove(dock == .left ? _Dock.right : _Dock.left);
    }
    if (close) {
      _open.remove(dock);
    } else {
      _open[dock] = tool;
    }
    _active = close ? null : tool;
  });

  void _toggleAll() => setState(() {
    if (_open.isEmpty) {
      _open.addAll(_saved);
    } else {
      _saved = {..._open};
      _open.clear();
    }
    _active = null;
  });

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(bgColor: _Ui.frame, color: _Ui.text, iconColor: _Ui.icon, fontSize: 13, lineHeight: 1.3),
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 660;
          final visible = {..._open};
          if (compact && visible.containsKey(_side)) visible.remove(_side == .left ? _Dock.right : _Dock.left);
          void toggle(_Tool tool) => _toggle(tool, compact: compact, close: visible[tool.dock] == tool);
          void select(_File file) => setState(() {
            _file = file;
            _active = null;
            if (box.maxWidth - _Rail.width * 2 < _SplitArea.singleWidth) {
              _open.remove(_Dock.left);
              _open.remove(_Dock.right);
            }
          });

          Widget? panel(_Dock dock) {
            final tool = visible[dock];
            if (tool == null) return null;
            return _Panel(
              key: ValueKey(tool),
              tool: tool,
              onHide: () => toggle(tool),
              session: _session,
              onSession: (index) => setState(() => _session = index),
              child: switch (tool) {
                .project => _Project(file: _file, onSelect: select),
                .notifications => _Notifications(cleared: _cleared, onClear: () => setState(() => _cleared = true)),
                .terminal => _Terminal(_session),
                _ => _ToolContent(tool, _file),
              },
            );
          }

          Widget rail({required bool right}) =>
              _Rail(right: right, visible: visible, active: _active, onToggle: toggle);

          return Column(
            crossAxisAlignment: .stretch,
            children: [
              _Toolbar(width: box.maxWidth, hidden: visible.isEmpty, onToggle: toggle, onToggleAll: _toggleAll),
              Expanded(
                child: Row(
                  crossAxisAlignment: .stretch,
                  children: [
                    rail(right: false),
                    Expanded(
                      child: _SplitArea(
                        left: panel(.left),
                        right: panel(.right),
                        bottom: panel(.bottom),
                        center: _Preview(file: _file, onSelect: select),
                      ),
                    ),
                    rail(right: true),
                  ],
                ),
              ),
              _StatusBar(_file),
            ],
          );
        },
      ),
    ),
  );
}
