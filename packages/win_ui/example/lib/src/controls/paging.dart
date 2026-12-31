import 'package:win_example/src/desktop/preferences.dart' show Wallpaper;
import 'package:win_example/src/desktop/wallpaper.dart' show WallpaperPicture;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 圆点、键盘和滑动共用页码，切换浏览方向不重新打开相册。
class const AlbumSample({super.key}) extends StatefulWidget {
  @override
  State<AlbumSample> createState() => _Album();
}

class _Album extends State<AlbumSample> {
  static const _pictures = <Wallpaper>[.fjord, .dusk, .ocean, .aurora, .dunes, .glacier, .silk, .indigo];
  int _page = 0;
  Axis _axis = .horizontal;

  void _open(int index) => setState(() => _page = index);

  @override
  Widget build(BuildContext context) {
    final vertical = _axis == .vertical;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        SizedBox(
          height: 284,
          child: Flex(
            direction: vertical ? .horizontal : .vertical,
            spacing: 8,
            children: [
              Expanded(
                child: WinFlipView(
                  itemCount: _pictures.length,
                  selectedIndex: _page,
                  orientation: _axis,
                  itemBuilder: (_, i) => WallpaperPicture(_pictures[i], fit: .cover),
                  onChanged: _open,
                ),
              ),
              WinPipsPager(
                pageCount: _pictures.length,
                maxVisible: _pictures.length,
                selectedIndex: _page,
                orientation: _axis,
                showButtons: false,
                onChanged: _open,
              ),
            ],
          ),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(child: DemoLine('${_page + 1} / ${_pictures.length}    ${_pictures[_page].title}')),
            WinToggleButton(
              key: const ValueKey('direction'),
              value: vertical,
              onChanged: (v) => setState(() => _axis = v ? .vertical : .horizontal),
              child: '纵向翻页',
            ),
          ],
        ),
      ],
    );
  }
}

/// 服务端分页的本地数据源。只为当前页生成记录，末页故意保留不足一页的数据。
class const PagingSample({super.key}) extends StatefulWidget {
  @override
  State<PagingSample> createState() => _Paging();
}

class _Paging extends State<PagingSample> {
  static const _total = 1000003;
  static const _size = 8;
  static const _count = (_total + _size - 1) ~/ _size;
  int _page = 0;
  int? _active;

  void _open(int page) {
    if (page == _page || page < 0 || page >= _count) return;
    setState(() {
      _page = page;
      _active = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final start = _page * _size + 1;
    final end = (start + _size - 1).clamp(1, _total);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        DemoCommands([
          const Text('转到第'),
          SizedBox(
            width: 142,
            child: WinNumberBox(
              value: _page + 1,
              min: 1,
              max: _count,
              step: 1,
              precision: 0,
              onChanged: (v) {
                if (v != null) _open(v.toInt() - 1);
              },
            ),
          ),
          const Text('页，共 $_count 页'),
        ]),
        SizedBox(
          height: 221,
          child: WinListBox<int>(
            options: [
              for (var i = start; i <= end; i++)
                .new(value: i, label: '项目报告 ${i.toString().padLeft(7, '0')}.pdf', leading: const WinStockIcon(.pdf)),
            ],
            selected: {?_active},
            rowHeight: 27,
            onChanged: (values) => setState(() => _active = values.firstOrNull),
          ),
        ),
        WinPagerControl(pageCount: _count, selectedIndex: _page, onChanged: _open),
        DemoLine('第 $start–$end 条，共 $_total 条'),
      ],
    );
  }
}
