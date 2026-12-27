import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import 'session.dart';
import 'shell_button.dart';
import 'wallpaper.dart';

/// 任务视图直接读窗口管理器。顶部可以先查看其他桌面，只有点击桌面或窗口才切换。
/// 拖动预览只转移同一个句柄，客户区、文件身份、贴靠位置和未提交的文字都保留。
class DesktopTaskView extends StatefulWidget {
  const DesktopTaskView({super.key});
  @override
  State<DesktopTaskView> createState() => _TaskViewState();
}

class _TaskViewState extends State<DesktopTaskView> {
  final _focus = FocusNode(debugLabel: '任务视图');
  final _scroll = ScrollController();
  final _strip = ScrollController();
  final _anchors = <WinWorkspace, GlobalKey>{};
  Timer? _hover;
  late DesktopSession session;
  WinWindowManager get manager => session.windows;
  WinWorkspace? _preview;
  WinWorkspace get space => _preview?.closed == false ? _preview! : manager.currentWorkspace;
  WinWindow? _selected;
  int _columns = 1;
  double _stride = 0;

  @override
  void dispose() {
    _hover?.cancel();
    _focus.dispose();
    _scroll.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _inspect(WinWorkspace desktop) {
    _hover?.cancel();
    if (desktop.closed) return;
    setState(() {
      _preview = desktop;
      _selected = null;
    });
    _focus.requestFocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final anchor = _anchors[desktop]?.currentContext;
      if (anchor != null) Scrollable.ensureVisible(anchor, alignment: .45);
    });
  }

  void _create([WinWindow? move]) {
    final next = manager.createWorkspace(activate: move == null);
    move?.moveTo(next);
    _inspect(next);
  }

  void _remove(WinWorkspace desk) {
    if (desk.close()) _inspect(manager.currentWorkspace);
  }

  Future<void> _rename(WinWorkspace desk) async {
    final name = await WinDialog.prompt(
      context,
      title: '重命名桌面',
      message: '输入桌面名称',
      initialValue: session.desktopName(desk),
      maxLength: 48,
    );
    if (!mounted) return;
    if (name != null) desk.name = name;
    _focus.requestFocus();
  }

  void _show(WinWindow w, [WinWindowMode? mode]) {
    session.dismiss();
    if (!space.active) space.activate();
    if (mode == null) {
      w.activate();
    } else {
      w.arrange(mode);
    }
  }

  void _close(WinWindow w) {
    if (!w.close() && !w.closed) _show(w);
  }

  List<MenuItem> _actions(WinWindow w) => [
    MenuItem(title: '切换到(S)', leading: const WinIcon(.restore), onPressed: () => _show(w)),
    if (w.resizable) ...[
      MenuItem(title: '贴靠到左侧(L)', onPressed: () => _show(w, .left)),
      MenuItem(title: '贴靠到右侧(R)', onPressed: () => _show(w, .right)),
    ],
    const MenuItem.divider(),
    MenuItem(
      title: '移动到(M)',
      children: [
        for (final desk in manager.workspaces)
          if (desk != w.workspace || w.onEveryWorkspace)
            MenuItem(title: session.desktopName(desk), onPressed: () => w.moveTo(desk)),
        MenuItem(title: '新建桌面', leading: const WinIcon(.add), onPressed: () => _create(w)),
      ],
    ),
    MenuItem(
      title: '在所有桌面上显示此窗口',
      selected: w.onEveryWorkspace,
      onPressed: () {
        if (w.onEveryWorkspace) {
          w.moveTo(space);
        } else {
          w.onEveryWorkspace = true;
        }
      },
    ),
    const MenuItem.divider(),
    MenuItem(title: '关闭(C)', shortcut: const Shortcut(.f4, alt: true), onPressed: () => _close(w)),
  ];

  /// 用实际网格跨度定位，而不是要求目标预览提前挂载。大批窗口仍按视口创建缩略图。
  void _select(List<WinWindow> windows, int index) {
    final next = index.clamp(0, windows.length - 1);
    setState(() => _selected = windows[next]);
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final top = next ~/ _columns * _stride;
    final bottom = top + _stride - 18;
    final offset = top < pos.pixels ? top : math.max(pos.pixels, bottom - pos.viewportDimension);
    if (offset != pos.pixels) _scroll.jumpTo(offset.clamp(0.0, pos.maxScrollExtent));
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (keys.isMetaPressed) return .ignored;
    if (keys.isControlPressed && (key == .arrowRight || key == .arrowLeft)) {
      final desks = manager.workspaces;
      _inspect(desks[(desks.indexOf(space) + (key == .arrowRight ? 1 : -1)) % desks.length]);
    } else if (const Shortcut(.keyD, control: true).matches(event)) {
      _create();
    } else if (const Shortcut(.f4, control: true).matches(event)) {
      _remove(space);
    } else if (const Shortcut(.f2).matches(event)) {
      _rename(space);
    } else {
      if (keys.isAltPressed || keys.isControlPressed || !_focus.hasPrimaryFocus) return .ignored;
      final tasks = space.frontToBack.toList();
      if (tasks.isEmpty) return .ignored;
      final index = math.max(0, tasks.indexWhere((w) => w == _selected));
      switch (key) {
        case .arrowLeft:
          _select(tasks, index - 1);
        case .arrowRight:
          _select(tasks, index + 1);
        case .arrowUp:
          _select(tasks, index - _columns);
        case .arrowDown:
          _select(tasks, index + _columns);
        case .home:
          _select(tasks, 0);
        case .end:
          _select(tasks, tasks.length - 1);
        case .enter || .numpadEnter:
          _show(tasks[index]);
        case .delete:
          if (event is KeyDownEvent) _close(tasks[index]);
        default:
          return .ignored;
      }
    }
    return .handled;
  }

  Widget _desktop(WinWorkspace desk, int index, bool mini) {
    final name = session.desktopName(desk);
    final current = space == desk;
    return WinContextMenu(
      key: _anchors.putIfAbsent(desk, GlobalKey.new),
      getItems: () => [
        MenuItem(title: '重命名', shortcut: const Shortcut(.f2), onPressed: () => _rename(desk)),
        MenuItem(title: '关闭桌面', disabled: manager.workspaces.length <= 1, onPressed: () => _remove(desk)),
      ],
      child: Div(
        event: .new(
          // 不能用进入事件：桌面条移动、拖曳缩略图经过时也会触发，不能因此卸载拖曳来源。
          onPointerHover: (_) {
            if (current || mini || _hover?.isActive == true) return;
            _hover = Timer(const Duration(milliseconds: 260), () => _inspect(desk));
          },
          onPointerExit: (_) => _hover?.cancel(),
        ),
        child: DragTarget<WinWindow>(
          onWillAcceptWithDetails: (data) => data.data.workspace != desk || data.data.onEveryWorkspace,
          onAcceptWithDetails: (data) {
            data.data.moveTo(desk);
            _inspect(desk);
          },
          builder: (context, hovered, _) => Div(
            key: ValueKey('virtual-desktop-$index'),
            style: .new(
              width: mini ? 140 : 176,
              bgColor: hovered.isNotEmpty ? const Color(0x45ffffff) : null,
              border: .only(
                borderBottom: .new(
                  borderWidth: 3,
                  borderColor: current ? const Color(0xffffffff) : const Color(0x34ffffff),
                ),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ShellButton(
                        key: ValueKey('desktop-name-$index'),
                        height: 34,
                        tooltip: '$name · 重命名',
                        onPressed: () => _rename(desk),
                        child: Div(
                          style: .new(alignment: .centerLeft, width: '100%'),
                          child: Text(name, style: .new(maxLines: 1, textOverflow: .ellipsis)),
                        ),
                      ),
                    ),
                    if (manager.workspaces.length > 1)
                      ShellButton(
                        key: ValueKey('remove-desktop-$index'),
                        tooltip: '关闭桌面',
                        width: 32,
                        height: 30,
                        onPressed: () => _remove(desk),
                        child: const Center(child: WinIcon(.close, size: 12)),
                      ),
                  ],
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => ShellButton(
                      key: ValueKey('inspect-desktop-$index'),
                      height: box.maxHeight,
                      label: '切换到 $name',
                      onPressed: () {
                        session.dismiss();
                        desk.activate();
                      },
                      child: mini
                          ? const Center(child: WinIcon(.taskView))
                          : _WorkspacePicture(session: session, desk: desk),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _newButton(bool large) => DragTarget<WinWindow>(
    onAcceptWithDetails: (data) => _create(data.data),
    builder: (context, dragged, _) => ShellButton(
      key: const ValueKey('new-desktop'),
      width: large ? 176 : 152,
      height: large ? 96 : 40,
      label: '新建桌面',
      selected: dragged.isNotEmpty,
      onPressed: _create,
      child: Row(
        mainAxisAlignment: .center,
        mainAxisSize: .min,
        spacing: 10,
        children: [
          WinIcon(.add, size: large ? 24 : 18),
          const Flexible(child: Text('新建桌面')),
        ],
      ),
    ),
  );

  Widget _desktops(BoxConstraints box) {
    final desks = manager.workspaces;
    _anchors.removeWhere((key, _) => key.closed);
    final show = desks.length > 1 || desks.first.name.isNotEmpty;
    final mini = box.maxHeight < 485 || box.maxWidth < 480;
    return SizedBox(
      height: !show
          ? 42
          : mini
          ? 68
          : 135,
      child: Row(
        crossAxisAlignment: .start,
        children: [
          Expanded(
            child: WinScrollStrip(
              label: '桌面',
              foreground: const Color(0xffffffff),
              controller: _strip,
              child: Row(
                spacing: 18,
                children: [
                  if (show)
                    for (final (i, desk) in desks.indexed) _desktop(desk, i, mini),
                  _newButton(show && !mini),
                ],
              ),
            ),
          ),
          ShellButton(
            width: 40,
            height: 40,
            tooltip: '关闭任务视图',
            onPressed: session.dismiss,
            child: const Center(child: WinIcon(.close)),
          ),
        ],
      ),
    );
  }

  Widget _card(WinWindow w, bool selected) => WinContextMenu(
    key: ObjectKey(w),
    getItems: () => _actions(w),
    child: WinDraggable<WinWindow>(
      data: w,
      dragAnchorStrategy: (draggable, context, position) => const Offset(95, 54),
      feedback: SizedBox(
        width: 190,
        height: 108,
        child: WinFlyoutSurface(
          translucent: false,
          child: WinWindowPreview(window: w, showClose: false, selected: true),
        ),
      ),
      childWhenDragging: const Div(style: .new(bgColor: .new(0x2affffff))),
      child: WinWindowPreview(
        key: ValueKey('view-window-${(w.id as AppInstance).pid}'),
        window: w,
        selected: selected,
        onPressed: () => _show(w),
        onClose: () => _close(w),
      ),
    ),
  );

  Widget _layout(BuildContext context, BoxConstraints box) {
    final pad = box.maxWidth > 600 ? 32.0 : 12.0;
    final windows = space.frontToBack.toList();
    final selected = windows.contains(_selected) ? _selected : windows.firstOrNull;
    final width = box.maxWidth - 2 * pad;
    _columns = math.max(1, (width / 315).floor());
    _stride = math.min(290.0, ((width + 18) / _columns - 18) / 1.61) + 18;
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, math.min(pad, 16), pad, 0),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          _desktops(box),
          const SizedBox(height: 18),
          Expanded(
            child: windows.isEmpty
                ? const Center(child: Text('没有打开的窗口'))
                : Scroll.sliver(
                    controller: _scroll,
                    slivers: [
                      SliverPadding(
                        padding: const .only(bottom: 18),
                        sliver: SliverGrid.builder(
                          crossAxisCount: _columns,
                          mainAxisSpacing: 18,
                          crossAxisSpacing: 18,
                          mainAxisExtent: _stride - 18,
                          itemCount: windows.length,
                          itemBuilder: (context, i) => _card(windows[i], windows[i] == selected),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    return Focus(
      autofocus: true,
      focusNode: _focus,
      onKeyEvent: _keys,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (session.prefs.transparency) DesktopWallpaper(preferences: session.prefs),
          WinFlyoutSurface(
            translucent: session.prefs.transparency,
            color: const Color(0xff12181e),
            tintOpacity: .57,
            child: ListenableBuilder(
              listenable: manager,
              builder: (context, _) => LayoutBuilder(builder: _layout),
            ),
          ),
        ],
      ),
    );
  }
}

/// 缩放的是现有窗口的图层，不再构建应用。只画最前面的三个非最小化窗口。
class const _WorkspacePicture({required final DesktopSession session, required final WinWorkspace desk})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(clipBehavior: .hardEdge),
    child: LayoutBuilder(
      builder: (context, box) {
        final area = session.workArea;
        final scale = math.min(box.maxWidth / math.max(area.width, 1), box.maxHeight / math.max(area.height, 1));
        final front = desk.frontToBack.where((w) => !w.minimized).take(3).toList();
        return ExcludeSemantics(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DesktopWallpaper(preferences: session.prefs),
              for (final w in front.reversed)
                Positioned.fromRect(
                  rect: MatrixUtils.transformRect(Matrix4.diagonal3Values(scale, scale, 1), w.boundsFor(area)),
                  child: WinWindowThumbnail(key: ObjectKey(w), window: w),
                ),
            ],
          ),
        );
      },
    ),
  );
}
