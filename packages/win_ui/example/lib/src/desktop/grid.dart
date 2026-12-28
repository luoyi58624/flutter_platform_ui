import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../explorer/app.dart' show ArchiveDialog;
import '../files/commands.dart';
import '../files/drag.dart';
import '../files/store.dart';
import 'catalog.dart';
import 'menu.dart';
import 'preferences.dart';
import 'session.dart';

/// 桌面图标与资源管理器的“桌面”是同一个目录。系统位置只作为入口，不写入目录。
class DesktopGrid extends StatefulWidget {
  const DesktopGrid({super.key});
  @override
  State<DesktopGrid> createState() => _DesktopGridState();
}

class _DesktopGridState extends State<DesktopGrid> {
  final _custom = <Entry, Offset>{};
  final _selection = <Entry>{};
  final _rects = <Entry, Rect>{};
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  FileStore get files => session.files;
  Entry? _hover, _down, _anchor, _edit, _drop;
  ({Entry item, PointerEvent up})? _lastTap;
  int? _pointer;
  Rect? _lasso;
  Offset _origin = Offset.zero, _drag = Offset.zero;
  Set<Entry> _originalSelection = {};
  bool _extend = false, _toggle = false, _moving = false;
  int _rows = 1;
  Size _cell = Size.zero, _area = Size.zero;
  final _menu = GlobalKey<PopupState>();
  FileDrag? _transfer;

  FilePasteTarget? _pasteTarget() => mounted && _edit == null ? (folder: files.desktop, paste: commands.paste) : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    session = DesktopSession.of(context);
    session.desktopPasteTarget = _pasteTarget;
  }

  @override
  void dispose() {
    if (session.desktopPasteTarget == _pasteTarget) session.desktopPasteTarget = null;
    _transfer?.cancel();
    super.dispose();
  }

  FileCommands get commands => FileCommands(
    context: context,
    session: session,
    location: files.desktop,
    selected: _selection.where(_rects.containsKey).toList(),
    open: session.openEntry,
    onExtract: (entry) => ArchiveDialog.show(context, session, entry),
    rename: _rename,
    select: _select,
  );

  void _select(List<Entry> items) {
    if (!mounted) return;
    setState(() {
      _selection
        ..clear()
        ..addAll(items);
      _anchor = items.lastOrNull;
    });
  }

  void _rename(Entry item) {
    if (!mounted || item.protected) return;
    setState(() => _edit = item);
  }

  List<Entry> _items() {
    if (!prefs.showIcons) return const [];
    final items = [
      if (prefs.showProfile) files.profile,
      if (prefs.showComputer) files.computer,
      if (prefs.showNetwork) files.network,
      if (prefs.showRecycle) files.recycle,
      ...files.desktop.children.where((file) => prefs.showHidden || !file.hidden),
    ];
    final order = prefs.iconOrder;
    if (order != .manual) {
      items.sort(
        (a, b) => switch (order) {
          .name => a.name.compareTo(b.name),
          .type => a.kind.index.compareTo(b.kind.index),
          .size => a.bytes.compareTo(b.bytes),
          .date => b.modified.compareTo(a.modified),
          .manual => 0,
        },
      );
    }
    return items;
  }

  Offset _fit(Offset position, {bool align = false}) {
    final left = align ? (position.dx / _cell.width).round() * _cell.width : position.dx;
    final top = align ? ((position.dy - 4) / _cell.height).round() * _cell.height + 4 : position.dy;
    return Offset(
      left.clamp(0.0, math.max(0.0, _area.width - _cell.width)),
      top.clamp(0.0, math.max(0.0, _area.height - _cell.height)),
    );
  }

  /// 先保留手动定位的图标，再按列给新增文件找空位，避免覆盖既有快捷方式。
  void _layout(Size size) {
    _area = size;
    final entries = _items();
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    _cell = Size(math.max(76, prefs.iconSize + 22), prefs.iconSize + 44 * scale.clamp(1, 1.45));
    _rows = math.max(1, ((size.height - 4) / _cell.height).floor());
    _rects.clear();
    final occupied = <Rect>[];
    final fixed = !prefs.autoArrange && prefs.iconOrder == .manual;
    if (fixed) {
      for (final item in entries) {
        if (_custom[item] case final pos?) {
          final candidate = _fit(pos) & _cell;
          if (!occupied.any((r) => r.overlaps(candidate.deflate(2)))) {
            _rects[item] = candidate;
            occupied.add(candidate);
          }
        }
      }
    }
    var index = 0;
    for (final item in entries) {
      if (_rects.containsKey(item)) continue;
      Rect candidate;
      do {
        candidate = Offset((index ~/ _rows) * _cell.width, 4 + (index % _rows) * _cell.height) & _cell;
        index++;
      } while (occupied.any((r) => r.overlaps(candidate.deflate(2))));
      _rects[item] = candidate;
    }
    _selection.removeWhere((e) => !_rects.containsKey(e));
    if (!_rects.containsKey(_edit)) _edit = null;
  }

  Entry? _hit(Offset pos, {bool ignoreSelected = false}) {
    for (final entry in _rects.entries) {
      if (ignoreSelected && _selection.contains(entry.key)) continue;
      if (entry.value.deflate(1).contains(pos)) return entry.key;
    }
    return null;
  }

  void _downAt(PointerDownEvent e) {
    if (_pointer != null || _edit != null) return;
    session.desktopFocus.requestFocus();
    final target = _hit(e.localPosition);
    final last = _lastTap;
    _lastTap = null;
    if (e.buttons == kSecondaryButton) {
      if (target == null || !_selection.contains(target)) _select([?target]);
      return;
    }
    if (e.buttons != kPrimaryButton) return;
    _extend = HardwareKeyboard.instance.isShiftPressed;
    _toggle = HardwareKeyboard.instance.isControlPressed;
    // 第二次按下只负责打开同一图标，不再启动框选、拖放或松手单击。
    if (target != null &&
        !_extend &&
        !_toggle &&
        !prefs.singleClick &&
        !prefs.tabletMode &&
        last != null &&
        last.item == target &&
        last.up.kind == e.kind &&
        e.timeStamp - last.up.timeStamp < const .new(milliseconds: 480) &&
        (e.position - last.up.position).distanceSquared < 36) {
      _select([target]);
      session.openEntry(target);
      return;
    }
    _pointer = e.pointer;
    _origin = e.localPosition;
    _down = target;
    _originalSelection = {..._selection};
    if (_extend && target != null && _rects.containsKey(_anchor)) {
      _range(target);
    } else if (_toggle && target != null) {
      setState(() {
        if (!_selection.add(target)) _selection.remove(target);
        _anchor = target;
      });
    } else if (!_toggle && !_extend && (target == null || !_selection.contains(target))) {
      _select([?target]);
    }
  }

  void _range(Entry target) {
    final list = _rects.keys.toList();
    final i = list.indexOf(_anchor ?? target), j = list.indexOf(target);
    if (i < 0 || j < 0) return;
    setState(() {
      _selection
        ..clear()
        ..addAll(list.getRange(math.min(i, j), math.max(i, j) + 1));
    });
  }

  void _move(PointerEventDetails details) {
    final e = details.pointerEvent as PointerMoveEvent;
    if (e.pointer != _pointer) return;
    final delta = e.localPosition - _origin;
    if (!_moving && delta.distanceSquared < 16) return;
    if (!_moving) details.lockMouseDrag();
    setState(() {
      _moving = true;
      if (_down == null) {
        _lasso = Rect.fromPoints(_origin, e.localPosition).intersect(Offset.zero & _area);
        _selection.clear();
        if (_toggle || _extend) _selection.addAll(_originalSelection);
        for (final pair in _rects.entries) {
          if (!_lasso!.overlaps(pair.value.deflate(6))) continue;
          if (_toggle && _originalSelection.contains(pair.key)) {
            _selection.remove(pair.key);
          } else {
            _selection.add(pair.key);
          }
        }
      } else {
        final site = FileSite.at(e);
        if (site?.desktop != true) {
          _drag = Offset.zero;
          _drop = null;
          _transfer ??= FileDrag(session, _selection.toList());
          _transfer!.update(context, e, site: site);
        } else {
          _transfer?.cancel();
          _transfer = null;
          _drag = delta;
          final target = _hit(e.localPosition, ignoreSelected: true);
          _drop = target != null && (target.writable || target == files.recycle) ? target : null;
        }
      }
    });
  }

  void _finish(PointerEvent e, {bool cancelled = false}) {
    if (e.pointer != _pointer) return;
    final item = _down;
    final target = _drop;
    final external = _transfer;
    _transfer = null;
    bool launch = false;
    if (cancelled) {
      external?.cancel();
      _select(_originalSelection.toList());
    } else if (_moving) {
      if (external != null) {
        external.release(context, e);
      } else if (item != null && target != null && _selection.every((e) => !e.protected)) {
        if (target == files.recycle) {
          commands.remove();
        } else {
          commands.sendTo(target, move: !HardwareKeyboard.instance.isControlPressed);
        }
      } else if (item != null && !prefs.autoArrange) {
        for (final entry in _selection) {
          final rect = _rects[entry];
          if (rect == null) continue;
          _custom[entry] = _fit(rect.topLeft + _drag, align: prefs.alignToGrid);
        }
        if (prefs.iconOrder != .manual) prefs.update((p) => p.iconOrder = .manual);
      }
    } else if (item != null && !_toggle && !_extend) {
      _select([item]);
      launch = prefs.singleClick || prefs.tabletMode;
      if (!launch) _lastTap = (item: item, up: e);
    }
    setState(() {
      _pointer = null;
      _moving = false;
      _down = null;
      _lasso = null;
      _drop = null;
      _drag = Offset.zero;
    });
    if (launch && item != null) session.openEntry(item);
  }

  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !HardwareKeyboard.instance.isControlPressed) return;
    prefs.update((p) => p.iconSize = (p.iconSize - e.scrollDelta.dy.sign * 4).clamp(24, 72));
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (_edit != null || event is KeyUpEvent || session.panel.value != .none || session.windows.active != null) {
      return .ignored;
    }
    if (commands.key(event)) return .handled;
    final keys = _rects.keys.toList();
    if (Shortcut.selectAll.matches(event)) {
      _select(keys);
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      _select([]);
    } else if (event.logicalKey == LogicalKeyboardKey.f5) {
      setState(() {});
    } else if (keys.isNotEmpty) {
      final current = keys.indexOf(_selection.lastOrNull ?? keys.first);
      final next = switch (event.logicalKey) {
        LogicalKeyboardKey.arrowUp => current - 1,
        LogicalKeyboardKey.arrowDown => current + 1,
        LogicalKeyboardKey.arrowLeft => current - _rows,
        LogicalKeyboardKey.arrowRight => current + _rows,
        LogicalKeyboardKey.home => 0,
        LogicalKeyboardKey.end => keys.length - 1,
        _ => null,
      };
      if (next == null) return .ignored;
      final item = keys[_selection.isEmpty ? 0 : next.clamp(0, keys.length - 1)];
      if (HardwareKeyboard.instance.isShiftPressed && _anchor != null) {
        _range(item);
      } else {
        _select([item]);
      }
    } else {
      return .ignored;
    }
    return .handled;
  }

  List<MenuItem> _itemsForMenu() {
    if (_selection.isNotEmpty) return commands.selectionItems;
    return [
      MenuItem(
        title: '查看(V)',
        children: [
          for (final (size, label) in const [(48.0, '大图标(R)'), (32.0, '中等图标(M)'), (24.0, '小图标(N)')])
            ShellMenu.choice(
              title: label,
              selected: prefs.iconSize == size,
              onPressed: () => prefs.update((p) => p.iconSize = size),
            ),
          const MenuItem.divider(),
          MenuItem(
            title: '自动排列图标(A)',
            selected: prefs.autoArrange,
            onPressed: () => prefs.update((p) => p.autoArrange = !p.autoArrange),
          ),
          MenuItem(
            title: '将图标与网格对齐(I)',
            selected: prefs.alignToGrid,
            onPressed: () => prefs.update((p) => p.alignToGrid = !p.alignToGrid),
          ),
          const MenuItem.divider(),
          MenuItem(
            title: '显示桌面图标(D)',
            selected: prefs.showIcons,
            onPressed: () => prefs.update((p) => p.showIcons = !p.showIcons),
          ),
        ],
      ),
      MenuItem(
        title: '排序方式(O)',
        children: [
          for (final (type, name) in const [
            (DesktopOrder.name, '名称'),
            (DesktopOrder.size, '大小'),
            (DesktopOrder.type, '项目类型'),
            (DesktopOrder.date, '修改日期'),
          ])
            ShellMenu.choice(
              title: name,
              selected: prefs.iconOrder == type,
              onPressed: () => prefs.update((p) => p.iconOrder = type),
            ),
        ],
      ),
      MenuItem(title: '刷新(E)', onPressed: () => setState(() {})),
      const MenuItem.divider(),
      ...commands.backgroundItems,
      const MenuItem.divider(),
      MenuItem(
        title: '显示设置(D)',
        leading: const ShellIcon('display', size: 16),
        onPressed: () => session.launch(.settings, page: 'display'),
      ),
      MenuItem(
        title: '个性化(R)',
        leading: const ShellIcon('personalize', size: 16),
        onPressed: () => session.launch(.settings, page: 'background'),
      ),
    ];
  }

  Widget _icon(Entry item, Rect rect, {bool ghost = false}) {
    final hovered = _hover == item || _drop == item;
    final selected = _selection.contains(item);
    final label = item.kind == .shortcut || !prefs.showExtensions ? item.stem : item.name;
    // 默认快捷方式在中号网格里把两个词分别居中；重命名和读屏仍使用原始文件名。
    final caption = item.target == DeskApp.controls.name && label == DeskApp.controls.title
        ? label.replaceFirst(' ', '\n')
        : label;
    final fill = selected
        ? hovered
              ? 0x66489fe7
              : 0x524493d7
        : hovered
        ? 0x32ffffff
        : 0;
    final line = selected
        ? 0x98badfff
        : hovered
        ? 0x75ffffff
        : 0;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
      child: Div(
        style: .new(
          bgColor: .new(fill),
          options: WinComponents.nativeLines,
          border: .all(borderColor: .new(line)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 3),
            ShellIcon.entry(item, size: prefs.iconSize),
            const SizedBox(height: 2),
            if (_edit != item)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Text(
                    caption,
                    style: .new(
                      fontSize: 12,
                      lineHeight: 1.22,
                      color: const .new(0xffffffff),
                      textDecorationLine: prefs.singleClick && hovered ? TextDecoration.underline : null,
                      textShadow: const [
                        Shadow(color: Color(0xe6000000), offset: Offset(0, 1), blurRadius: 1.6),
                        Shadow(color: Color(0x95000000), blurRadius: 3.5),
                      ],
                      maxLines: 2,
                      textAlign: .center,
                      textOverflow: .ellipsis,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return Positioned.fromRect(
      key: ghost ? null : ValueKey('desktop-${item.id}'),
      rect: rect,
      child: ghost
          ? Div(
              style: .new(pointerEvents: .none, opacity: .65),
              semantics: const .new(exclude: true),
              child: body,
            )
          : FileSite(
              item: item,
              directory: files.desktop,
              onReceived: _select,
              desktop: true,
              child: Div(
                semantics: .new(label: label, button: true, selected: selected, onTap: () => session.openEntry(item)),
                child: Div(
                  semantics: const .new(exclude: true),
                  style: .new(opacity: files.isCut(item) || item.hidden ? .55 : 1),
                  child: body,
                ),
              ),
            ),
    );
  }

  Widget _editor(Entry item, Rect cell) {
    final width = math.min(184.0, _area.width);
    return Positioned(
      left: (cell.center.dx - width / 2).clamp(0.0, _area.width - width),
      top: (cell.top + prefs.iconSize + 5).clamp(0.0, math.max(0, _area.height - 28)),
      width: width,
      child: FileNameEditor(
        key: ObjectKey(item),
        entry: item,
        onEnd: () {
          if (!mounted) return;
          setState(() => _edit = null);
          if (session.windows.active == null) session.desktopFocus.requestFocus();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: files,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          _layout(constraints.biggest);
          return Stack(
            fit: StackFit.expand,
            children: [
              WinContextMenu(
                popupKey: _menu,
                style: ShellMenu.fileStyle(context),
                getItems: _itemsForMenu,
                child: Focus(
                  focusNode: session.desktopFocus,
                  autofocus: true,
                  onKeyEvent: _keys,
                  child: Div(
                    event: .new(
                      onPointerHover: (e) {
                        final item = _hit(e.localPosition);
                        if (item != _hover) setState(() => _hover = item);
                      },
                      onPointerExit: (_) {
                        if (_hover != null) setState(() => _hover = null);
                      },
                    ),
                    child: FileSite(
                      directory: files.desktop,
                      desktop: true,
                      onReceived: _select,
                      child: Div(
                        key: const ValueKey('desktop-grid'),
                        event: .new(
                          behavior: .opaque,
                          onPointerDown: (e) => _downAt(e.pointerEvent as PointerDownEvent),
                          onPointerMove: _move,
                          onPointerUp: (e) => _finish(e.pointerEvent),
                          onPointerCancel: (e) => _finish(e, cancelled: true),
                          onPointerSignal: (e) => _wheel(e.pointerEvent as PointerSignalEvent),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            for (final pair in _rects.entries) _icon(pair.key, pair.value),
                            if (_lasso case final rect? when !rect.isEmpty)
                              Positioned.fromRect(
                                rect: rect,
                                child: Div(
                                  style: .new(
                                    bgColor: const .new(0x332478d6),
                                    options: WinComponents.nativeLines,
                                    border: .all(borderColor: const .new(0xff2074c5)),
                                  ),
                                ),
                              ),
                            if (_drag != Offset.zero)
                              for (final pair in _rects.entries)
                                if (_selection.contains(pair.key))
                                  _icon(pair.key, pair.value.shift(_drag), ghost: true),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_edit case final entry?) _editor(entry, _rects[entry]!),
            ],
          );
        },
      ),
    );
  }
}
