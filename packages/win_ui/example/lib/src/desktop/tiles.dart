part of 'start.dart';

/// 磁贴仅组装应用内容与拖放规则。格子补位、尺寸、键盘与鼠标外观由 win_ui 负责。
class const _Tiles({required final StartLayout layout, required final List<MenuItem> Function(DeskApp) actions})
    extends StatefulWidget {
  @override
  State<_Tiles> createState() => _TilesState();
}

class _TilesState extends State<_Tiles> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  final _scroll = GlobalKey<ScrollState>();

  Widget _calendar(bool roomy) => ListenableBuilder(
    listenable: session.calendar,
    builder: (context, _) => ShellClock(
      builder: (time) {
        final events = session.calendar.on(time);
        final today = Column(
          mainAxisSize: .min,
          children: [
            Text(ShellClock.days[time.weekday - 1], style: .new(fontSize: 13)),
            Text('${time.day}', style: .new(fontWeight: .w300, fontSize: 39, lineHeight: 1.1)),
          ],
        );
        if (!roomy || events.isEmpty) return FittedBox(fit: BoxFit.scaleDown, child: today);
        final next = events.where((e) => e.end.isAfter(time)).firstOrNull ?? events.last;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 15),
          child: Row(
            spacing: 12,
            children: [
              Flexible(
                flex: 2,
                child: FittedBox(fit: BoxFit.scaleDown, child: today),
              ),
              Expanded(
                flex: 3,
                child: LayoutBuilder(
                  builder: (context, box) {
                    const style = Style(fontSize: 12, lineHeight: 1.25, maxLines: 1, textOverflow: .ellipsis);
                    final line = MediaQuery.textScalerOf(context).scale(12) * 1.25;
                    final lines = (box.maxHeight / line).floor();
                    return Column(
                      mainAxisSize: .min,
                      crossAxisAlignment: .start,
                      children: [
                        if (lines >= 2) Text(next.clock, style: style),
                        Flexible(
                          child: Text(
                            next.title,
                            style: style.copyWith(fontWeight: FontWeight.w600, maxLines: lines >= 3 ? 2 : 1),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  /// 只有显式添加到虚拟收藏夹中的照片才替换默认桌面图，不在磁贴上自动暴露截图或最近文件。
  Widget _picture() => ValueListenableBuilder(
    valueListenable: session.favoritePictures,
    builder: (context, favorites, _) {
      if (favorites.isNotEmpty) {
        final fs = session.files;
        final item = fs
            .search(fs.computer, '', showHidden: false)
            .where((e) => e.kind == .image && favorites.contains(e.id))
            .firstOrNull;
        if (item != null) return WallpaperPicture.entry(item, fit: BoxFit.cover);
      }
      return const WallpaperPicture(.windows, fit: BoxFit.cover);
    },
  );

  Widget _button(DeskApp app, WinTileSize size) {
    final small = size == .small;
    final live = !small && !prefs.highContrast && prefs.start.live(app);
    final picture = live && app == .photos;
    return WinTileButton(
      key: ValueKey('tile-${app.name}'),
      label: app.title,
      onPressed: () => session.launch(app),
      foreground: prefs.shellInk,
      background: widget.layout.tileTint,
      image: picture ? _picture() : null,
      badge: picture ? app.icon(17) : null,
      child: picture
          ? const SizedBox.shrink()
          : live && app == .calendar
          ? _calendar(size == .wide || size == .large)
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: app.icon(
                small
                    ? 23
                    : size == .large
                    ? 58
                    : 38,
              ),
            ),
    );
  }

  void _edgeScroll(DragTargetDetails<AppLink> d) {
    final scroll = _scroll.currentState;
    if (scroll == null) return;
    final box = context.findRenderObject()! as RenderBox;
    final dy = box.globalToLocal(d.offset + const Offset(28, 28)).dy;
    final step = dy < 30
        ? -12.0
        : dy > box.size.height - 30
        ? 12.0
        : 0.0;
    final next = (scroll.offset + step).clamp(0.0, scroll.maxScrollExtent);
    if (next != scroll.offset) scroll.jumpTo(next);
  }

  Widget _destination(StartGroup? group, Widget child, {DeskApp? target}) => DragTarget<AppLink>(
    onWillAcceptWithDetails: (d) =>
        d.data.app != target && (target != null || group == null || !group.items.contains(d.data.app)),
    onMove: _edgeScroll,
    onAcceptWithDetails: (d) {
      if (session.draggingApp.value != d.data.app || !prefs.installed(d.data.app)) return;
      prefs.update((p) => p.start.move(d.data.app, to: group, target: target));
    },
    builder: (context, items, _) => Stack(
      fit: .passthrough,
      children: [
        child,
        if (items.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: Div(
                style: .new(
                  border: .all(borderColor: prefs.shellInk, borderWidth: 2),
                  bgColor: prefs.shellInk.withValues(alpha: .12),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  WinTileItem _tile(StartGroup group, DeskApp app) {
    final size = prefs.start.sizeOf(app);
    return WinTileItem(
      size: size,
      child: KeyedSubtree(
        key: ValueKey(app),
        child: _destination(
          group,
          ContextMenu(
            getMenus: () => widget.actions(app),
            child: AppDrag(app: app, child: _button(app, size)),
          ),
          target: app,
        ),
      ),
    );
  }

  Widget _group(StartGroup group, double width, int index) => SizedBox(
    key: ObjectKey(group),
    width: width,
    child: _destination(
      group,
      Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          _GroupHeading(group: group, index: index),
          WinTileGrid(columns: widget.layout.tileColumns, items: [for (final app in group.items) _tile(group, app)]),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    final groups = prefs.start.groups;
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.min(StartLayout.groupWidth, math.max(100.0, box.maxWidth - 24));
        final full = prefs.fullStart;
        return Scroll(
          key: _scroll,

          children: [
            Padding(
              padding: .fromLTRB(9, full && box.maxHeight > 460 ? 60 : 4, 10, 20),
              child: ValueListenableBuilder(
                valueListenable: session.draggingApp,
                builder: (context, app, _) => Wrap(
                  alignment: full ? .center : .start,
                  spacing: StartLayout.groupGap,
                  runSpacing: 9,
                  children: [
                    if (groups.isEmpty) const Padding(padding: .all(20), child: Text('在应用上单击右键，可将它固定到“开始”屏幕。')),
                    for (final (i, group) in groups.indexed) _group(group, width, i),
                    if (!full || app != null)
                      SizedBox(
                        width: full ? box.maxWidth - 19 : width,
                        child: Div(
                          style: .new(alignment: .topCenter, width: '100%'),
                          child: _destination(
                            null,
                            SizedBox(
                              key: const ValueKey('new-tile-group'),
                              width: width,
                              height: 52,
                              child: app == null
                                  ? null
                                  : Div(
                                      style: .new(bgColor: prefs.shellInk.withValues(alpha: .08)),
                                      child: const Center(child: Text('拖到此处创建新组')),
                                    ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 编辑组名时按 Escape 取消，Enter 或移出焦点提交。编辑中的 IME 组字不触发开始菜单搜索。
class const _GroupHeading({required final StartGroup group, required final int index}) extends StatefulWidget {
  @override
  State<_GroupHeading> createState() => _GroupHeadingState();
}

class _GroupHeadingState extends State<_GroupHeading> {
  final _input = GlobalKey<InputState>();
  final _focus = FocusNode(debugLabel: '磁贴组名');
  final _draft = ValueNotifier('');
  bool _editing = false, _hover = false;
  StartGroup get group => widget.group;
  late DesktopPreferences prefs;

  @override
  void dispose() {
    _draft.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _edit() {
    _draft.value = group.name;
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_editing) return;
      _focus.requestFocus();
      _input.currentState?.setSelection(TextSelection(baseOffset: 0, extentOffset: group.name.length));
    });
  }

  void _finish({bool cancel = false}) {
    if (!mounted || !_editing) return;
    final text = _input.currentState?.text;
    setState(() => _editing = false);
    if (!cancel && text != null && text.trim() != group.name) prefs.update((p) => p.start.rename(group, text));
  }

  List<MenuItem> _actions() => [
    MenuItem(title: '重命名组', onPressed: _edit),
    MenuItem(
      title: '上移',
      disabled: widget.index == 0,
      onPressed: () => prefs.update((p) => p.start.reorder(group, widget.index - 1)),
    ),
    MenuItem(
      title: '下移',
      disabled: widget.index >= prefs.start.groups.length - 1,
      onPressed: () => prefs.update((p) => p.start.reorder(group, widget.index + 1)),
    ),
    const MenuItem.divider(),
    MenuItem(
      title: '从“开始”屏幕取消固定组',
      leading: const WinIcon(.unpin),
      onPressed: () => prefs.update((p) => p.start.unpinGroup(group)),
    ),
  ];

  Widget _editor() => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, _) => .skipRemainingHandlers,
    child: Input(
      key: _input,
      focusNode: _focus,
      modelValue: _draft,
      maxLength: 48,
      placeholder: '命名组',
      onSubmitted: (_) => _finish(),
      onBlur: (_) => _finish(),
      onKeyEvent: (_, e) {
        if (_input.currentState?.editingValue.value.composing.isCollapsed == false) return .ignored;
        if (e is KeyDownEvent && e.logicalKey == .escape) {
          _finish(cancel: true);
          return .handled;
        }
        return .ignored;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    prefs = DesktopSession.of(context).prefs;
    final title = group.name.isEmpty ? '命名组' : group.name;
    return SizedBox(
      height: 38,
      child: _editing
          ? Center(child: _editor())
          : Div(
              event: .new(
                onPointerEnter: (_) => setState(() => _hover = true),
                onPointerExit: (_) => setState(() => _hover = false),
              ),
              child: ContextMenu(
                getMenus: _actions,
                child: ShellButton(
                  key: ValueKey('tile-group-${widget.index}'),
                  onPressed: _edit,
                  label: '$title · 重命名组',
                  height: 38,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: .new(
                            fontSize: 13,
                            color: group.name.isEmpty ? prefs.shellInk.withValues(alpha: .7) : prefs.shellInk,
                            maxLines: 1,
                            textOverflow: .ellipsis,
                          ),
                        ),
                      ),
                      if (_hover) ...[const WinIcon(.menu, size: 13), const SizedBox(width: 8)],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
