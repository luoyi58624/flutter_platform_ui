import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/desktop/wallpaper.dart' show WallpaperPicture;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 贴近“开始”菜单的混排磁贴。拖放仅改变这份快捷方式列表，鼠标单击和键盘可启动对应窗口。
class const TileSample({super.key}) extends StatefulWidget {
  @override
  State<TileSample> createState() => _Tiles();
}

typedef _Tile = ({String page, String title, WinSymbol icon, int fill});

class _Tiles extends State<TileSample> {
  final _tiles = <_Tile>[
    (page: 'zoom', title: '图片', icon: .picture, fill: 0xff0063b1),
    (page: 'dates', title: '日历', icon: .calendar, fill: 0xff0078d4),
    (page: 'console', title: '命令行', icon: .terminal, fill: 0xff323232),
    (page: 'dialogs', title: '对话框', icon: .message, fill: 0xff5c2d91),
    (page: 'people', title: '人脉', icon: .people, fill: 0xff00796b),
    (page: 'colors', title: '颜色', icon: .palette, fill: 0xffc2396b),
    (page: 'documents', title: '文档', icon: .document, fill: 0xff005a9e),
  ];
  WinTileSize _size = .wide;

  void _move(String page, String to) {
    final from = _tiles.indexWhere((t) => t.page == page);
    final target = _tiles.indexWhere((t) => t.page == to);
    if (from < 0 || target < 0 || from == target) return;
    setState(() => _tiles.insert(target, _tiles.removeAt(from)));
  }

  Widget _tile(_Tile tile) => DragTarget<String>(
    key: ValueKey('target-${tile.page}'),
    onWillAcceptWithDetails: (d) => d.data != tile.page && _tiles.any((t) => t.page == d.data),
    onAcceptWithDetails: (d) => _move(d.data, tile.page),
    builder: (context, candidates, _) => WinDraggable(
      key: ValueKey('drag-${tile.page}'),
      data: tile.page,
      feedback: Div(
        style: .new(width: 80, height: 80, bgColor: .new(tile.fill), alignment: .center),
        child: WinIcon(tile.icon, color: const .new(0xffffffff), size: 30),
      ),
      child: WinTileButton(
        key: ValueKey('launch-${tile.page}'),
        label: tile.title,
        background: .new(tile.fill),
        foreground: const .new(0xffffffff),
        image: tile.page == 'zoom' ? const WallpaperPicture(.fjord, fit: .cover) : null,
        onPressed: () => DesktopSession.of(context).launch(.controls, page: tile.page),
        child: WinIcon(candidates.isEmpty ? tile.icon : .download, color: const .new(0xffffffff), size: 29),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoCommands([
        const Text('图片尺寸：'),
        for (final (size, text) in const <(WinTileSize, String)>[
          (.small, '小'),
          (.medium, '中'),
          (.wide, '宽'),
          (.large, '大'),
        ])
          Radio.toggle(
            toggleable: false,
            value: _size == size,
            label: text,
            onChanged: (_) => setState(() => _size = size),
          ),
      ]),
      LayoutBuilder(
        builder: (context, box) => WinTileGrid(
          columns: box.maxWidth < 370 ? 4 : 8,
          items: [for (final tile in _tiles) .new(size: tile.page == 'zoom' ? _size : .medium, child: _tile(tile))],
        ),
      ),
      const Text('单击打开演示窗口；拖到另一块磁贴上调整顺序。'),
    ],
  );
}
