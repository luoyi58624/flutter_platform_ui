part of 'photos.dart';

extension _Gallery on _Photos {
  List<Entry> _items() {
    final pattern = query.value.trim().toLowerCase();
    return [
      for (final item in pictures)
        if ((section != .favorites || _star(item)) &&
            (section != .folders || folder == null || item.parent == folder) &&
            (pattern.isEmpty ||
                item.name.toLowerCase().contains(pattern) ||
                (item.parent?.name.toLowerCase().contains(pattern) ?? false)))
          item,
    ];
  }

  void _search(bool open) {
    update(() {
      searching = open;
      if (!open) query.value = '';
    });
    if (open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (alive && searching) search.requestFocus();
      });
    } else {
      focus.requestFocus();
    }
  }

  void _select(_Section next) {
    update(() {
      section = next;
      folder = null;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    focus.requestFocus();
  }

  /// 相机只在用户点下命令时请求示例权限。编码后再次检查，防止撤销许可、关闭窗口后仍写入。
  Future<void> _camera() async {
    if (busy) return;
    update(() => busy = true);
    try {
      if (!s.device.requestSample(.camera, .photos)) {
        final open = await WinDialog.confirm(
          context,
          title: '需要相机权限',
          message: '请在“隐私”中允许“照片”使用示例相机。不会访问电脑上的摄像头。',
          accept: '打开设置',
        );
        if (alive && open) s.launch(.settings, page: 'camera');
        return;
      }
      final save = await WinDialog.show<bool>(
        context,
        width: 560,
        builder: (ctx) => WinDialog(
          title: '示例相机',
          padding: const EdgeInsets.all(12),
          actions: [
            WinButton(
              key: const ValueKey('photo-shutter'),
              primary: true,
              onTap: (_) => Navigator.pop(ctx, true),
              child: '拍照',
            ),
            WinButton(onTap: (_) => Navigator.pop(ctx, false), child: '取消'),
          ],
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: WallpaperPicture(.ocean, fit: BoxFit.cover),
              ),
              SizedBox(height: 8),
              Text('示例画面 · 照片将保存到“图片”文件夹，不会调用实际摄像头。'),
            ],
          ),
        ),
      );
      bool allowed() => alive && s.screen.value == .desktop && s.device.accepts(.camera, .photos);
      if (save != true || !allowed()) return;
      final png = await WallpaperPicture.cameraSample();
      if (!allowed()) return;
      final stamp = FileStore.formatTime(s.localNow).replaceAll('/', '-').replaceAll(':', '-');
      final image = fs.saveCapture(fs.pictures, '照片 $stamp.png', png, photo: true);
      _show(image, list: [image, ...pictures.where((e) => e != image)]);
    } on FileProblem catch (error) {
      if (alive) s.notice('未能保存照片', error.message, source: .photos);
    } on Exception {
      if (alive) s.notice('未能保存照片', '请稍后重试。', source: .photos);
    } finally {
      update(() => busy = false);
    }
  }

  Widget _heading(double width, List<Entry> items) {
    final short = width < 565 || MediaQuery.textScalerOf(context).scale(14) > 20;
    return ColoredBox(
      color: chrome,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            if (searching) ...[
              _tool('end-search', '返回集锦', .back, () => _search(false)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.35,
                    child: WinSearchBox<String>(
                      key: const ValueKey('photo-query'),
                      focusNode: search,
                      modelValue: query,
                      placeholder: '按名称或文件夹搜索',
                      onChanged: (_) => _refresh(),
                    ),
                  ),
                ),
              ),
            ] else ...[
              if (folder != null) ...[
                _tool('folder-up', '返回文件夹', .back, () => _select(.folders)),
                Expanded(
                  child: Text(
                    folder!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ] else if (short) ...[
                WinMenuButton(
                  key: const ValueKey('photo-sections'),
                  width: 42,
                  height: 44,
                  tooltip: '导航',
                  items: [
                    for (final tab in _Section.values)
                      MenuItem(title: tab.label, selected: section == tab, onPressed: () => _select(tab)),
                  ],
                  child: const WinIcon(.menu, size: 18),
                ),
                Expanded(
                  child: Text(
                    section.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
              ] else ...[
                for (final tab in _Section.values)
                  WinCommandButton(
                    key: ValueKey('photo-${tab.name}'),
                    height: 48,
                    onPressed: () => _select(tab),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            width: 2,
                            color: section == tab ? s.prefs.accent : const Color(0x00000000),
                          ),
                        ),
                      ),
                      child: Text(
                        tab.label,
                        style: TextStyle(
                          color: ink,
                          fontSize: 16,
                          fontWeight: section == tab ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
              ],
              _tool('search', '搜索照片 (Ctrl+F)', .search, () => _search(true)),
              if (width >= 340) _tool('open', '打开文件 (Ctrl+O)', .folder, _open),
              _tool('camera', '示例相机', .camera, busy ? null : _camera),
              if (width >= 425) _tool('play', '幻灯片放映 (F5)', .play, items.isEmpty ? null : () => _present(true)),
              WinMenuButton(
                key: const ValueKey('photo-options'),
                width: 42,
                height: 44,
                tooltip: '更多选项',
                items: [
                  MenuItem(title: '打开文件…', onPressed: _open, shortcut: const Shortcut(.keyO, primary: true)),
                  MenuItem(
                    title: '幻灯片放映',
                    onPressed: () => _present(true),
                    disabled: items.isEmpty,
                    shortcut: const Shortcut(.f5),
                  ),
                  const MenuItem.divider(),
                  MenuItem(title: '打开图片文件夹', onPressed: () => s.openEntry(fs.pictures)),
                  MenuItem(title: '打开捕获位置', onPressed: () => s.openEntry(s.device.captureLocation(fs))),
                  MenuItem(
                    title: '相机隐私设置',
                    onPressed: () => s.launch(.settings, page: 'camera'),
                  ),
                ],
                child: const WinIcon(.more, size: 18),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _gallery(double width) {
    final items = _items();
    final grouping = section == .folders && folder == null;
    final groups = <Entry, List<Entry>>{};
    if (grouping) {
      for (final item in items) {
        groups.putIfAbsent(item.parent!, () => []).add(item);
      }
    }
    final folders = groups.keys.toList();
    final inset = width >= 600 ? 24.0 : 12.0;
    final columns = math.max(1, ((width - 2 * inset) / 184).round());
    final tile = (width - 2 * inset - (columns - 1) * 4) / columns;
    final label = grouping
        ? '文件夹'
        : searching && query.value.isNotEmpty
        ? '搜索结果'
        : section == .favorites
        ? '我的收藏'
        : '所有照片';
    return Column(
      children: [
        _heading(width, items),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WinIcon(section == .favorites ? .favorite : .picture, size: 44, color: muted),
                        const SizedBox(height: 14),
                        Text(
                          query.value.isNotEmpty
                              ? '找不到匹配的照片'
                              : section == .favorites
                              ? '将喜欢的照片添加到收藏夹'
                              : '这里还没有照片',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        WinHyperlink(
                          query.value.isNotEmpty ? '清除搜索' : '打开文件',
                          onPressed: query.value.isNotEmpty ? () => _search(false) : _open,
                        ),
                      ],
                    ),
                  ),
                )
              : CustomScrollView(
                  key: PageStorageKey((instance.pid, section, folder?.id, searching)),
                  controller: scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(inset, 21, inset, 15),
                        child: Wrap(
                          spacing: 14,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(label, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w400)),
                            Text(
                              grouping ? '${groups.length} 个文件夹' : '${items.length} 张',
                              style: TextStyle(fontSize: 14, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(inset, 0, inset, 18),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                          mainAxisExtent: tile * .84 + (grouping ? 65 : 0),
                        ),
                        itemCount: grouping ? folders.length : items.length,
                        itemBuilder: (context, i) {
                          if (grouping) {
                            final dir = folders[i];
                            final values = groups[dir]!;
                            return WinCommandButton(
                              key: ValueKey('album-${dir.id}'),
                              tooltip: dir.path,
                              style: const Style(padding: EdgeInsets.zero),
                              onPressed: () => update(() => folder = dir),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: WallpaperPicture.entry(values.first, fit: BoxFit.cover, cacheWidth: 460),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(5, 4, 5, 5),
                                    child: MediaQuery.withClampedTextScaling(
                                      maxScaleFactor: 1.3,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            dir.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w600),
                                          ),
                                          Text(
                                            '${values.length} 张',
                                            maxLines: 1,
                                            style: TextStyle(color: muted, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          final item = items[i];
                          return WinContextMenu(
                            getItems: () => [
                              MenuItem(
                                title: '查看',
                                onPressed: () => _show(item, list: items),
                              ),
                              MenuItem(title: _star(item) ? '从收藏夹中删除' : '添加到收藏夹', onPressed: () => _favorite(item)),
                              ..._actions(item),
                            ],
                            child: WinCommandButton(
                              key: ValueKey('picture-${item.id}'),
                              tooltip: '${item.name}\n${item.timeText}',
                              style: const Style(padding: EdgeInsets.zero),
                              onPressed: () => _show(item, list: items),
                              child: _PhotoTile(
                                entry: item,
                                favorite: _star(item),
                                cacheWidth: (tile * MediaQuery.devicePixelRatioOf(context)).ceil(),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// 只让光标所在的缩略图重建。悬停时显出文件名，不在整张图片上铺一层选中色。
class const _PhotoTile({required final Entry entry, required final bool favorite, required final int cacheWidth})
    extends StatefulWidget {
  @override
  State<_PhotoTile> createState() => _TileState();
}

class _TileState extends State<_PhotoTile> {
  bool hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => hover = true),
    onExit: (_) => setState(() => hover = false),
    child: Stack(
      fit: StackFit.expand,
      children: [
        WallpaperPicture.entry(widget.entry, fit: BoxFit.cover, cacheWidth: widget.cacheWidth),
        if (widget.favorite)
          const Positioned(
            top: 8,
            right: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0x8f000000), shape: BoxShape.circle),
              child: Padding(
                padding: EdgeInsets.all(6),
                child: WinIcon(.favorite, size: 18, color: Color(0xffffffff)),
              ),
            ),
          ),
        if (hover)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 25, 9, 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xbc000000)],
                ),
              ),
              child: Text(
                widget.entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xffffffff), fontSize: 13),
              ),
            ),
          ),
      ],
    ),
  );
}
