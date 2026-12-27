part of 'app.dart';

/// 大图标视图显示照片缩略图；小图标使用关联应用。
class const _FileImage({required final Entry item, required final double size}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (size > 28 && item.kind == .image && (item.target != null || item.png != null)) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: const Color(0xffffffff),
              border: Border.all(color: const Color(0xffb3b3b3)),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 3, offset: Offset(1, 1))],
            ),
            child: WallpaperPicture.entry(item, cacheWidth: (MediaQuery.devicePixelRatioOf(context) * size).ceil()),
          ),
        ),
      );
    }
    return ShellIcon.entry(item, size: size);
  }
}

class const _Icons({super.key, required final _ExplorerState owner, required final bool active})
    extends StatefulWidget {
  @override
  State<_Icons> createState() => _IconsState();
}

/// 组头与项目共用一个纵向滚动视口。用每组几何计算键盘漫游，不给不可见项挂载焦点或渲染对象。
typedef _GridGroup = ({List<Entry> items, int columns, double top, double height});

class _IconsState extends State<_Icons> {
  _ExplorerState get owner => widget.owner;
  ExplorerModel get model => owner.model;
  final _scroll = ScrollController();
  final _groups = <_GridGroup>[];
  late int _location;

  @override
  void initState() {
    super.initState();
    _location = model.routeRevision;
  }

  @override
  void didUpdateWidget(_Icons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (model.routeRevision != _location) {
      _location = model.routeRevision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.jumpTo(0);
        if (model.current case final e?) reveal(e);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void reveal(Entry e) {
    if (!_scroll.hasClients) return;
    for (final g in _groups) {
      final index = g.items.indexOf(e);
      if (index < 0) continue;
      final y = g.top + index ~/ g.columns * g.height;
      final pos = _scroll.position;
      final bottom = y + g.height - pos.viewportDimension;
      final desired = y < pos.pixels
          ? y
          : bottom > pos.pixels
          ? bottom
          : pos.pixels;
      if (desired != pos.pixels) _scroll.jumpTo(desired.clamp(0, pos.maxScrollExtent));
      return;
    }
  }

  KeyEventResult _key(FocusNode focus, KeyEvent event) {
    if (!mounted ||
        !_scroll.hasClients ||
        event is KeyUpEvent ||
        !focus.hasPrimaryFocus ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        owner.editing != null) {
      return .ignored;
    }
    final items = _groups.expand((g) => g.items).toList();
    if (items.isEmpty) return .ignored;
    final current = model.current;
    final pos = current == null ? -1 : items.indexOf(current);
    final group = _groups.where((g) => g.items.contains(current)).firstOrNull ?? _groups.first;
    final page = math.max(1, (_scroll.position.viewportDimension / group.height).floor() - 1) * group.columns;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => pos - 1,
      LogicalKeyboardKey.arrowRight => pos + 1,
      LogicalKeyboardKey.arrowUp => pos < 0 ? items.length - 1 : pos - group.columns,
      LogicalKeyboardKey.arrowDown => pos < 0 ? 0 : pos + group.columns,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => items.length - 1,
      LogicalKeyboardKey.pageUp => pos - page,
      LogicalKeyboardKey.pageDown => pos + page,
      _ => null,
    };
    if (next == null) return .ignored;
    final e = items[next.clamp(0, items.length - 1)];
    owner.point(e, keyboard: true);
    reveal(e);
    return .handled;
  }

  Widget _header(String text, int count, double h) {
    final collapsed = owner._collapsed.contains(text);
    final color = Color(owner.dark ? 0xff77c2ff : 0xff005fb8);
    return SizedBox(
      height: h,
      child: WinCommandButton(
        key: ValueKey('section-$text'),
        onPressed: () {
          setState(() {
            if (!owner._collapsed.add(text)) owner._collapsed.remove(text);
          });
        },
        semanticLabel: '$text，$count 个项目，${collapsed ? "展开" : "折叠"}',
        style: const Style(width: '100%', height: '100%', padding: EdgeInsets.zero),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              const SizedBox(width: 3),
              WinIcon(collapsed ? .right : .down, size: 12, color: owner.muted),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(0, constraints.maxWidth - 44)),
                child: Text(
                  '$text ($count)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 16, height: 1.25),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ColoredBox(
                  color: owner.edge,
                  child: const SizedBox(height: 1, width: double.infinity),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }

  Widget _name(Entry e, {bool center = false}) {
    if (owner.editing == e) return FileNameEditor(key: ObjectKey(e), entry: e, onEnd: owner.endRename);
    return Text(
      model.display(e),
      maxLines: center ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.left,
      style: TextStyle(
        fontSize: 13,
        color: owner.ink,
        height: 1.3,
        decoration: owner.prefs.singleClick ? TextDecoration.underline : null,
      ),
    );
  }

  Widget _info(String label) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: owner.muted, fontSize: 13, height: 1.3),
  );

  Widget _drive(Entry e) {
    final ratio = e.driveBytes == 0 ? 0.0 : 1 - e.freeBytes / e.driveBytes;
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _name(e),
          const SizedBox(height: 3),
          WinProgressBar(
            value: ratio,
            height: 14,
            semanticLabel: '已用空间',
            color: Color(ratio >= .9 ? 0xffc7221b : 0xff26a0da),
            background: Color(owner.dark ? 0xff484848 : 0xffe6e6e6),
          ),
          const SizedBox(height: 2),
          _info('${FileStore.formatBytes(e.freeBytes)} 可用，共 ${FileStore.formatBytes(e.driveBytes)}'),
        ],
      ),
    );
  }

  Widget _tile(Entry e, {required bool recent}) {
    final layout = model.layout;
    final vertical = !model.grouped && layout.index <= ExplorerLayout.medium.index;
    final size = recent ? 16.0 : layout.iconSize;
    final icon = Opacity(
      opacity: model.files.isCut(e) || e.hidden ? .55 : 1,
      child: _FileImage(item: e, size: size),
    );
    Widget child;
    if (vertical) {
      child = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: icon),
          const SizedBox(height: 3),
          _name(e, center: true),
        ],
      );
    } else if (recent) {
      child = Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Expanded(flex: 5, child: _name(e)),
          if (MediaQuery.sizeOf(context).width >= 590) ...[
            const SizedBox(width: 10),
            Expanded(flex: 6, child: _info(e.parent?.path ?? '')),
          ],
        ],
      );
    } else {
      final spacious = layout == .tiles || layout == .content;
      final subtitle = model.quick && spacious
          ? e.parent?.name
          : e.folder
          ? null
          : '${e.type}  ${e.sizeText}';
      child = Row(
        children: [
          icon,
          SizedBox(width: spacious ? 9 : 5),
          if (e.kind == .drive && spacious)
            _drive(e)
          else
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _name(e),
                  if (spacious && subtitle != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(child: _info(subtitle)),
                        if (model.quick && owner.fs.pinned.contains(e)) ...[
                          const SizedBox(width: 7),
                          WinIcon(.pin, size: 12, color: owner.muted),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          if (layout == .content && MediaQuery.sizeOf(context).width > 600) ...[
            const SizedBox(width: 14),
            Flexible(child: _info('修改日期: ${e.timeText}')),
          ],
        ],
      );
    }
    final selected = model.contains(e);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
      child: FileSite(
        item: e,
        directory: model.folder,
        onReceived: owner.select,
        child: WinSelectionItem(
          key: ValueKey('file-${e.id}'),
          selected: selected,
          current: model.current == e,
          active: widget.active,
          semanticLabel: owner.editing == e ? null : e.name,
          onSelect: () => owner.point(e),
          onOpen: owner.single
              ? null
              : () {
                  if (owner.editing == null) owner.open(e);
                },
          onContextMenu: (offset) => owner.contextMenu(e, offset),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: recent ? 7 : 5),
            child: owner.checks
                ? Row(
                    children: [
                      SizedBox.square(
                        dimension: 18,
                        child: Center(
                          child: WinCheckbox(value: selected, onChanged: (_) => owner.point(e, toggle: true)),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Expanded(child: child),
                    ],
                  )
                : child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final text = (scaler.scale(13) * 1.3).ceilToDouble();
    return Focus(
      focusNode: owner.listFocus,
      onKeyEvent: _key,
      child: WinScrollFrame(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = math.max(1.0, box.maxWidth - 30);
            final layout = model.layout;
            final slivers = <Widget>[];
            _groups.clear();
            var top = 0.0;
            void group(String? label, List<Entry> items, {bool recent = false}) {
              if (label != null) {
                final height = math.max(36.0, scaler.scale(16) * 1.3 + 10);
                slivers.add(
                  SliverPadding(
                    padding: const EdgeInsets.only(left: 8, right: 12),
                    sliver: SliverToBoxAdapter(child: _header(label, items.length, height)),
                  ),
                );
                top += height;
                if (owner._collapsed.contains(label)) return;
              }
              if (items.isEmpty) return;
              final target = recent
                  ? width
                  : switch (layout) {
                      .huge => 210.0,
                      .large => 124.0,
                      .medium => 100.0,
                      .tiles => model.computer ? 261.0 : 248.0,
                      .content => width,
                      .small => 166.0,
                      _ => 190.0,
                    };
              final count = math.max(1, (width / target).floor());
              final available = math.min(width, count * target * 1.21);
              final h = recent
                  ? math.max(26.0, text + 9)
                  : switch (layout) {
                      .tiles => math.max(66.0, 2 * text + 30),
                      .content => math.max(58.0, text * 2 + 14),
                      .small || .list => math.max(26.0, text + 9),
                      _ => layout.iconSize + text * 2 + 15,
                    };
              _groups.add((items: items, columns: count, top: top, height: h));
              final rows = (items.length / count).ceil();
              top += rows * h + 6;
              slivers.add(
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(17, 0, 13 + width - available, 6),
                  sliver: SliverGrid.builder(
                    itemCount: items.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: count, mainAxisExtent: h),
                    itemBuilder: (context, i) => _tile(items[i], recent: recent),
                  ),
                ),
              );
            }

            if (model.grouped && model.computer) {
              group('文件夹', owner.fs.favorites);
              group('设备和驱动器', owner.fs.drives);
            } else if (model.grouped && model.quick) {
              group('常用文件夹', model.rows.where((e) => e.folder).toList());
              if (owner.prefs.showRecent) group('最近使用的文件', model.rows.where((e) => !e.folder).toList(), recent: true);
            } else {
              group(null, model.rows);
            }
            if (model.rows.isEmpty) {
              slivers.add(
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Center(child: _info(model.searching ? '没有与搜索条件匹配的项。' : '此文件夹为空。')),
                  ),
                ),
              );
            }
            return CustomScrollView(controller: _scroll, slivers: slivers);
          },
        ),
      ),
    );
  }
}
