import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'shell_button.dart';

/// 同一开关可出现在网络面板、操作中心和设置中。读取会话当前状态，不在磁贴中复制。
class const DesktopQuickAction(
  final QuickAction action, {
  super.key,
  final VoidCallback? onEdit,
  final VoidCallback? onSelect,
}) extends StatelessWidget {
  bool? _value(DesktopSession s) {
    final p = s.prefs;
    return switch (action) {
      .tablet => p.tabletMode,
      .network || .wifi => p.wifi,
      .bluetooth => p.bluetooth,
      .focus => p.focusAssist,
      .night => p.nightLight,
      .flight => p.airplane,
      .notifications => p.notifications,
      .battery => p.saver,
      .location => s.device.locationServices,
      .nearby => s.device.nearbySharing,
      .magnifier => p.magnifier,
      .project => s.device.project && s.device.connected(.display),
      .volume || .display || .settings || .lock || .tasks || .note || .clipboard => null,
    };
  }

  void _invoke(DesktopSession s) {
    final prefs = s.prefs;
    final device = s.device;
    switch (action) {
      case .tablet:
        prefs.update((p) => p.tabletMode = !p.tabletMode);
      case .network:
        s.show(.network);
      case .bluetooth:
        prefs.setBluetooth(!prefs.bluetooth);
      case .settings:
        s.launch(.settings);
      case .focus:
        prefs.update(
          (p) => p.focusPolicy = switch (p.focusPolicy) {
            .off => .priority,
            .priority => .alarms,
            .alarms => .off,
          },
        );
      case .night:
        prefs.update((p) => p.nightLight = !p.nightLight);
      case .flight:
        prefs.setAirplane(!prefs.airplane);
      case .display || .project:
        s.launch(.settings, page: action.settingsPage);
      case .lock:
        s.dismiss();
        s.screen.value = .locked;
      case .notifications:
        prefs.update((p) => p.notifications = !p.notifications);
      case .tasks:
        s.launch(.tasks);
      case .note:
        s.launch(.notepad, newWindow: true);
      case .battery:
        prefs.update((p) => p.saver = !p.saver);
      case .clipboard:
        s.show(.clipboard);
      case .nearby:
        device.change(() => device.nearbySharing = !device.nearbySharing);
      case .location:
        device.change(() => device.locationServices = !device.locationServices);
      case .wifi:
        prefs.setWifi(!prefs.wifi);
      case .volume:
        s.show(.volume);
      case .magnifier:
        prefs.update((p) => p.magnifier = !p.magnifier);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = DesktopSession.of(context);
    final title = action == .focus && onSelect == null
        ? switch (s.prefs.focusPolicy) {
            .priority => '仅优先通知',
            .alarms => '仅闹钟',
            .off => action.title,
          }
        : action.title;
    final tile = WinQuickAction(
      key: ValueKey('quick-${action.name}'),
      icon: action.symbol,
      label: title,
      tooltip: title == action.title ? null : action.title,
      value: _value(s),
      onPressed: onSelect ?? () => _invoke(s),
    );
    if (onSelect != null) return tile;
    return WinContextMenu(
      items: [
        if (action.settingsPage != null)
          MenuItem(
            title: '转到“设置”',
            leading: const WinIcon(.settings),
            onPressed: () => s.launch(.settings, page: action.settingsPage),
          ),
        if (onEdit != null) MenuItem(title: '编辑快速操作', leading: const WinIcon(.edit), onPressed: onEdit),
      ],
      child: tile,
    );
  }
}

/// 视口高度不足时压缩通知区，操作本身仍保留常规高度并可滚动。
/// 先在本地草稿中重排；切换浮层、取消或 Esc 均丢弃草稿。
class const DesktopQuickActions({super.key, required final double maxHeight, required final bool edit})
    extends StatefulWidget {
  @override
  State<DesktopQuickActions> createState() => _ActionsState();
}

class _ActionsState extends State<DesktopQuickActions> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  Color get ink => prefs.shellInk;
  Color get link => prefs.useDarkShell ? Color.lerp(prefs.accent, const Color(0xffffffff), .56)! : prefs.accent;
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  final _focus = FocusNode(debugLabel: '编辑快速操作');
  List<QuickAction>? _draft;
  QuickAction? _selected;
  bool _started = false;
  bool? _expanded;
  bool get editing => _draft != null;
  List<QuickAction> get items => _draft ?? prefs.quickActions;
  static const _columns = 4;
  static const _row = 70.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    session = DesktopSession.of(context);
    if (!_started && widget.edit) _begin();
    _started = true;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _begin([QuickAction? target]) {
    _draft = [...prefs.quickActions];
    _select(target ?? items.firstOrNull);
  }

  void _finish({bool save = false}) {
    if (save) prefs.setQuickActions(items);
    setState(() {
      _selected = null;
      _draft = null;
    });
  }

  void _select(QuickAction? target) {
    _selected = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !editing || target != _selected) return;
      _focus.requestFocus();
      if (target == null || !_scroll.hasClients) return;
      final top = items.indexOf(target) ~/ _columns * _row;
      final p = _scroll.position;
      final end = top + _row - 4 - p.viewportDimension;
      if (top < p.pixels || end > p.pixels) _scroll.jumpTo((top < p.pixels ? top : end).clamp(0, p.maxScrollExtent));
    });
  }

  void _remove(QuickAction item) {
    final index = items.indexOf(item);
    if (index < 0 || !editing) return;
    setState(() {
      _draft!.removeAt(index);
      _select(items.isEmpty ? null : items[math.min(index, items.length - 1)]);
    });
  }

  void _move(QuickAction item, int index) {
    if (!editing || index < 0 || index >= items.length || !items.contains(item)) return;
    setState(() {
      _draft!
        ..remove(item)
        ..insert(index, item);
      _select(item);
    });
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (!editing || event is KeyUpEvent) return .ignored;
    if (event.logicalKey == .escape) {
      _finish();
      return .handled;
    }
    final selected = _selected;
    if (selected == null || !node.hasPrimaryFocus) return .ignored;
    final index = items.indexOf(selected);
    final target = switch (event.logicalKey) {
      .arrowLeft => index - 1,
      .arrowRight => index + 1,
      .arrowUp => index - _columns,
      .arrowDown => index + _columns,
      .home => 0,
      .end => items.length - 1,
      _ => null,
    };
    if (target != null) {
      if (target < 0 || target >= items.length) return .handled;
      if (HardwareKeyboard.instance.isControlPressed) {
        _move(selected, target);
      } else {
        setState(() => _select(items[target]));
      }
    } else if (event.logicalKey == .delete && event is KeyDownEvent) {
      _remove(selected);
    } else if (event.logicalKey == .enter && event is KeyDownEvent) {
      _finish(save: true);
    } else {
      return .ignored;
    }
    return .handled;
  }

  void _dragScroll(Offset global) {
    final view = _viewport.currentContext?.findRenderObject();
    if (!_scroll.hasClients || view is! RenderBox || !view.hasSize) return;
    final position = _scroll.position;
    if (position.maxScrollExtent == 0) return;
    final point = view.globalToLocal(global);
    if (point.dx < 0 || point.dx > view.size.width) return;
    final dy = point.dy < 14
        ? -12.0
        : point.dy > view.size.height - 14
        ? 12.0
        : 0.0;
    final next = (position.pixels + dy).clamp(0.0, position.maxScrollExtent);
    if (position.pixels != next) _scroll.jumpTo(next);
  }

  Widget _editable(QuickAction item) {
    final index = items.indexOf(item);
    final selected = _selected == item;
    final tile = DesktopQuickAction(item, onSelect: () => setState(() => _select(item)));
    return WinContextMenu(
      items: [
        MenuItem(
          title: '向前移动',
          disabled: index == 0,
          leading: const WinIcon(.left),
          onPressed: () => _move(item, index - 1),
        ),
        MenuItem(
          title: '向后移动',
          disabled: index == items.length - 1,
          leading: const WinIcon(.right),
          onPressed: () => _move(item, index + 1),
        ),
        MenuItem(title: '取消固定', leading: const WinIcon(.unpin), onPressed: () => _remove(item)),
      ],
      child: DragTarget<QuickAction>(
        onWillAcceptWithDetails: (d) => d.data != item,
        onAcceptWithDetails: (d) => _move(d.data, index),
        builder: (_, candidates, _) => Stack(
          fit: StackFit.expand,
          children: [
            WinDraggable<QuickAction>(
              data: item,
              onDragUpdate: (event) => _dragScroll(event.globalPosition),
              feedback: SizedBox(
                width: 82,
                height: 66,
                child: ColoredBox(
                  color: prefs.accent,
                  child: Center(child: WinIcon(item.symbol, size: 22, color: const Color(0xffffffff))),
                ),
              ),
              childWhenDragging: Opacity(opacity: .3, child: tile),
              child: Opacity(opacity: 1, child: tile),
            ),
            if (selected || candidates.isNotEmpty)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: candidates.isEmpty ? ink : link, width: candidates.isEmpty ? 1.5 : 3),
                  ),
                ),
              ),
            PositionedDirectional(
              top: 1,
              end: 1,
              child: WinCommandButton(
                key: ValueKey('unpin-${item.name}'),
                width: 25,
                height: 25,
                tooltip: '取消固定${item.title}',
                style: const Style(
                  bgColor: Color(0x99000000),
                  onHover: Style(bgColor: Color(0xff333333)),
                ),
                onPressed: () => _remove(item),
                child: const WinIcon(.unpin, size: 14, color: Color(0xffffffff)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<QuickAction> visible) {
    if (visible.isEmpty) {
      return SizedBox(
        height: 52,
        child: Center(child: Text(editing ? '选择“添加”以固定快速操作' : '尚未固定快速操作', style: const TextStyle(fontSize: 12))),
      );
    }
    final height = ((visible.length + _columns - 1) ~/ _columns) * _row - 4;
    // 整行收纳；小窗口滚到末尾不应露出半行按钮，更不能裁掉选中项的标题。
    final rows = math.max(1, (widget.maxHeight - (editing ? 70 : 32) + 4) ~/ _row);
    return SizedBox(
      key: _viewport,
      height: math.min(height, rows * _row - 4),
      child: WinScrollFrame(
        verticalStep: _row,
        child: SingleChildScrollView(
          controller: _scroll,
          child: SizedBox(
            height: height,
            child: WinUniformGrid(
              columns: _columns,
              spacing: 4,
              children: [
                for (final item in visible)
                  if (editing)
                    _editable(item)
                  else
                    DesktopQuickAction(item, onEdit: () => setState(() => _begin(item))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _command(String title, String id, VoidCallback invoke, {WinSymbol? symbol}) => ShellButton(
    key: ValueKey('actions-$id'),
    height: 32,
    width: symbol == null ? 60 : 72,
    onPressed: invoke,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (symbol != null) ...[WinIcon(symbol, size: 13, color: link), const SizedBox(width: 5)],
        Text(title, style: TextStyle(fontSize: 13, color: link)),
      ],
    ),
  );

  Widget _editorBar() {
    final available = QuickAction.values.where((a) => !items.contains(a));
    return Row(
      children: [
        Expanded(
          child: WinMenuButton(
            key: const ValueKey('actions-add'),
            width: 76,
            height: 33,
            disabled: available.isEmpty,
            semanticLabel: '添加快速操作',
            items: [
              for (final item in available)
                MenuItem(
                  title: item.title,
                  leading: WinIcon(item.symbol),
                  onPressed: () {
                    if (!mounted || !editing || items.contains(item)) return;
                    setState(() {
                      _draft!.add(item);
                      _select(item);
                    });
                  },
                ),
            ],
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                WinIcon(.add, size: 13),
                SizedBox(width: 6),
                Text('添加', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
        Expanded(
          child: _command(
            '重置',
            'reset',
            () => setState(() {
              _draft = [...QuickAction.defaults];
              _select(items.first);
            }),
          ),
        ),
        Expanded(child: _command('取消', 'cancel', _finish)),
        Expanded(child: _command('完成', 'done', () => _finish(save: true), symbol: .check)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final expanded = _expanded ?? (prefs.actionsExpanded && widget.maxHeight >= 252);
    return Focus(
      focusNode: _focus,
      onKeyEvent: _keys,
      child: ListenableBuilder(
        listenable: session.device,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editing)
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 4, 4, 9),
                child: Text(
                  '拖动或按 Ctrl + 方向键排列快速操作',
                  style: TextStyle(fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              )
            else
              Row(
                children: [
                  if (items.length > _columns)
                    _command(expanded ? '折叠' : '展开', 'expand', () {
                      setState(() => _expanded = !expanded);
                      prefs.update((p) => p.actionsExpanded = !expanded);
                    }),
                  const Spacer(),
                  _command('编辑', 'edit', () => setState(_begin), symbol: .edit),
                ],
              ),
            _grid(editing || expanded ? items : items.take(_columns).toList()),
            if (editing) ...[const SizedBox(height: 6), _editorBar()],
          ],
        ),
      ),
    );
  }
}
