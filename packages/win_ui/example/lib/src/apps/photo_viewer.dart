part of 'photos.dart';

extension _Picture on _Photos {
  List<MenuItem> _actions(Entry item) => [
    MenuItem(title: '设为桌面背景', onPressed: () => _use(item)),
    MenuItem(title: '设为锁屏界面', onPressed: () => _use(item, lock: true)),
    const MenuItem.divider(),
    MenuItem(title: '在文件夹中显示', onPressed: () => _reveal(item)),
    MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => fs.copy([item])),
    MenuItem(title: '删除', disabled: !_removable(item), shortcut: ShellMenu.delete, onPressed: () => _delete(item)),
  ];

  List<MenuItem> _more(Entry item) => [
    MenuItem(title: '打开文件…', onPressed: _open, shortcut: const Shortcut(.keyO, primary: true)),
    MenuItem(title: '幻灯片放映', onPressed: () => _present(true), shortcut: const Shortcut(.f5)),
    MenuItem(title: '照片信息', onPressed: _toggleInfo, selected: details, shortcut: const Shortcut(.keyI)),
    MenuItem(title: '旋转视图', onPressed: _turn, shortcut: const Shortcut(.keyR, primary: true)),
    const MenuItem.divider(),
    ..._actions(item),
  ];

  Widget _commands(Entry item, double width) {
    final full = width > 640 && MediaQuery.textScalerOf(context).scale(14) < 20;
    final favorite = _star(item);
    return Div(
      style: .new(bgColor: chrome),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            if (full)
              WinCommandButton(
                key: const ValueKey('photo-back'),
                height: 48,
                style: const Style(padding: EdgeInsets.symmetric(horizontal: 14)),
                onPressed: () => _show(null),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WinIcon(.back, color: ink),
                    const SizedBox(width: 12),
                    Text('查看所有照片', style: .new(color: ink, fontSize: 14)),
                  ],
                ),
              )
            else
              _tool('back', '查看所有照片', .back, () => _show(null)),
            const Spacer(),
            _tool('zoom-out', '缩小', .zoomOut, zoom > 1 ? () => viewport.currentState?.zoomTo(zoom / 1.25) : null),
            _tool('zoom-in', '放大', .zoomIn, zoom < 16 ? () => viewport.currentState?.zoomTo(zoom * 1.25) : null),
            if (width > 465)
              _tool('fit', zoom > 1 ? '适应窗口 (Ctrl+0)' : '原始大小', zoom > 1 ? .contract : .expand, () {
                final state = viewport.currentState;
                if (state != null) state.zoomTo(zoom > 1 ? 1 : state.actualZoom);
              }),
            if (width > 320) _tool('rotate', '顺时针旋转视图 (Ctrl+R)', .rotate, _turn),
            if (width > 265)
              _tool('like', favorite ? '从收藏夹中删除' : '添加到收藏夹', .favorite, () => _favorite(item), selected: favorite),
            if (width > 372) _tool('delete', '删除 (Delete)', .trash, _removable(item) ? () => _delete(item) : null),
            const Spacer(),
            if (width > 430) _tool('info', '照片信息 (I)', .info, _toggleInfo, selected: details),
            if (width > 500) _tool('play', '幻灯片放映 (F5)', .play, () => _present(true)),
            WinMenuButton(
              key: const ValueKey('photo-more'),
              width: 42,
              height: 44,
              tooltip: '更多操作',
              getItems: () => _more(item),
              child: const WinIcon(.more, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metadata(Entry item) {
    final size = WallpaperPicture.dimensions(item);
    final properties = [
      ('文件名', item.name),
      ('拍摄或修改日期', item.timeText),
      ('尺寸', '${size.width.toInt()} × ${size.height.toInt()}'),
      ('文件大小', '${FileStore.formatBytes(item.bytes)}  (${item.bytes} 字节)'),
      ('文件类型', item.type),
      ('文件路径', item.path),
    ];
    return Div(
      style: .new(bgColor: surface),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 18),
              const Expanded(
                child: Text(
                  '照片信息',
                  style: .new(fontSize: 20, fontWeight: .w600, maxLines: 1, textOverflow: .ellipsis),
                ),
              ),
              _tool('end-info', '关闭照片信息', .close, _toggleInfo),
            ],
          ),
          Expanded(
            child: Scroll(
              primary: false,
              builder: (context, viewport) => Padding(padding: const .fromLTRB(18, 8, 14, 22), child: viewport),
              children: [
                for (final (label, value) in properties) ...[
                  Text(label, style: .new(color: muted, fontSize: 13)),
                  const SizedBox(height: 3),
                  Text(value, style: .new(color: ink, fontSize: 15)),
                  const SizedBox(height: 17),
                ],
                Div(
                  style: .new(alignment: .centerLeft, width: '100%'),
                  child: WinHyperlink('在文件夹中显示', key: const ValueKey('photo-locate'), onPressed: () => _reveal(item)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo(Entry item) {
    final size = WallpaperPicture.dimensions(item);
    final values = available;
    final index = values.indexOf(item);
    final picture = WinZoomView(
      key: viewport,
      contentSize: rotation.isEven ? size : size.flipped,
      onZoomChanged: (z) => update(() => zoom = z),
      child: RotatedBox(quarterTurns: rotation, child: WallpaperPicture.entry(item)),
    );
    return Div(
      style: .new(bgColor: .new(presentation || s.prefs.dark ? 0xff000000 : 0xffeeeeee)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (presentation) picture else WinContextMenu(getItems: () => _more(item), child: picture),
          if (zoom == 1 && values.length > 1) ...[
            Div(
              style: .new(alignment: .centerLeft, width: '100%', height: '100%'),
              child: _tool('prev', '上一张', .left, () => _advance(-1), white: true),
            ),
            Div(
              style: .new(alignment: .centerRight, width: '100%', height: '100%'),
              child: _tool('next', '下一张', .right, () => _advance(1), white: true),
            ),
          ],
          if (presentation)
            Div(
              style: .new(alignment: .bottomCenter, width: '100%', height: '100%'),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _tool('pause', paused ? '继续放映' : '暂停放映', paused ? .play : .pause, _pause, white: true),
                    _tool('end', '退出放映 (Esc)', .close, () => _present(false), white: true),
                  ],
                ),
              ),
            )
          else
            Positioned(
              bottom: 12,
              left: 12,
              child: IgnorePointer(
                child: Div(
                  style: .new(bgColor: const .new(0x8f000000), padding: const .symmetric(horizontal: 9, vertical: 5)),
                  child: Text(
                    zoom > 1 ? '${(zoom * 100).round()}%' : '${index + 1} / ${values.length}',
                    style: .new(color: const .new(0xffffffff), fontSize: 13),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _viewer(Entry item, double width) {
    final overlay = width < 640 || MediaQuery.textScalerOf(context).scale(14) > 21;
    return Column(
      children: [
        if (!presentation) _commands(item, width),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Offstage(offstage: details && overlay, child: _photo(item)),
              ),
              if (details) SizedBox(width: overlay ? width : 294, child: _metadata(item)),
            ],
          ),
        ),
      ],
    );
  }
}
