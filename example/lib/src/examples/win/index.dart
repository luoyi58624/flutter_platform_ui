import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;

import 'layout/index.dart';
import 'windows/index.dart';

part 'apps/index.dart';
part 'apps/desktop.dart';
part 'apps/documents.dart';
part 'apps/gallery.dart';
part 'apps/tools.dart';
part 'icons.dart';
part 'start.dart';
part 'taskbar.dart';

/// 示例桌面。菜单触发器只包住图标和空白区域，不覆盖任务栏或窗口。
class Win10System extends StatefulWidget {
  const Win10System({super.key, required this.wrapDesktop, required this.menuSwitch});

  final Widget Function(Widget desktop) wrapDesktop;
  final Widget menuSwitch;

  @override
  State<Win10System> createState() => _Win10SystemState();
}

class _Win10SystemState extends State<Win10System> {
  final _selection = BoxSelectionController();
  final _desktopKey = GlobalKey();
  final _apps = _Programs();
  WinWindowController get _windows => _apps.windows;

  @override
  void dispose() {
    _selection.dispose();
    _apps.dispose();
    super.dispose();
  }

  void _open(_Entry entry) => _apps.open(entry);

  void _toggle(_Entry entry) {
    final window = _windows[entry];
    if (window == null) {
      _open(entry);
    } else if (window == _windows.active) {
      window.minimize();
    } else {
      window.activate();
    }
  }

  Widget _tile(_Entry entry) => BoxSelectable(
    value: entry,
    selectedStyle: const Style(
      bgColor: Color(0x6062b2eb),
      border: Border.all(borderColor: Color(0x99cdeaff)),
    ),
    style: const Style(width: 74, border: Border.all(borderColor: Color(0x00000000))),
    child: Div(
      key: ValueKey('desktop-${entry.name}'),
      style: const Style(
        width: '100%',
        padding: EdgeInsets.only(top: 3, bottom: 2),
        onHover: Style(bgColor: Color(0x27bfe3ff)),
        onFocusVisible: Style(bgColor: Color(0x44bfe3ff)),
      ),
      event: Event(
        onTap: (e) {
          if (e.keyEvent != null) _open(entry);
        },
        onDoubleTap: (_) => _open(entry),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Stack(
            children: [
              entry.icon(48),
              if (entry.shortcut)
                const Positioned(
                  bottom: 0,
                  left: 0,
                  child: Icon.svg(
                    '<svg viewBox="0 0 12 12"><rect fill="white" width="12" height="12"/>'
                    '<path fill="#2867ac" d="M2 11Q1 4 6 4V1l5 5-5 4V7Q3 7 2 11Z"/></svg>',
                    size: 12,
                  ),
                ),
            ],
          ),
          Div(
            style: const Style(
              width: '100%',
              maxLines: 2,
              textOverflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              fontFamily: 'Segoe UI',
              fontFamilyFallback: ['Microsoft YaHei UI', 'Microsoft YaHei'],
              fontSize: 12,
              lineHeight: 1.3,
              color: Color(0xffffffff),
              textShadow: [Shadow(color: Color(0xed000000), blurRadius: 2, offset: Offset(0, 1))],
            ),
            child: entry.caption,
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _apps.preferences,
    builder: (context, preferences, _) => Win10Layout(
      wallpaper: preferences.wallpaper ? const AssetImage('assets/desktop.jpg') : null,
      desktop: widget.wrapDesktop(
        BoxSelection(
          key: _desktopKey,
          controller: _selection,
          selectionColor: const Color(0x330078d7),
          child: Win10DesktopGrid(
            maxRows: 5,
            trailing: [
              if (preferences.icons) ...[_tile(_Entry.wallpaper), _tile(_Entry.document)],
            ],
            children: [
              if (preferences.icons)
                for (final entry in _Entry.desktop) _tile(entry),
            ],
          ),
        ),
      ),
      windows: [WinWindowManager(controller: _windows)],
      taskbar: ListenableBuilder(
        listenable: _windows,
        builder: (context, _) => _Taskbar(
          menuSwitch: widget.menuSwitch,
          windows: _windows,
          onOpen: _open,
          onSelect: _toggle,
          showClock: preferences.clock,
        ),
      ),
    ),
  );
}
