import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 目录树和虚拟表格共用一份筛选条件。切换目录不替换表头、列宽、焦点和排序控制器。
class const DataSample({super.key}) extends StatefulWidget {
  @override
  State<DataSample> createState() => _Data();
}

class _Data extends State<DataSample> {
  static const _names = ['文档', '图片', '下载', '音乐'];
  static const _ext = ['txt', 'png', 'zip', 'mp3'];
  static const _icons = <WinStockSymbol>[.documents, .pictures, .downloads, .music];
  final _tree = TreeController(
    selectedKey: -1,
    expandedKeys: const [-1],
    items: [
      .new(
        value: -1,
        label: '全部文件',
        leading: const WinStockIcon(.folderFull),
        children: [
          for (var i = 0; i < _names.length; i++) .new(value: i, label: _names[i], leading: WinStockIcon(_icons[i])),
        ],
      ),
    ],
  );
  late final _rows = List<Map<String, Object?>>.generate(2048, (i) {
    final f = i % _names.length;
    return {
      'id': i,
      'title': '${_names[f]} ${(i + 1).toString().padLeft(4, '0')}.${_ext[f]}',
      'size': 1 + (i * 733) % 8192,
      'kind': _ext[f].toUpperCase(),
      'folder': f,
    };
  }, growable: false);
  late final _table = TableController(
    rowKey: 'id',
    sortRequired: true,
    headerCellBuilder: WinDetailsHeader.buildCell,
    data: _rows,
    columns: const [
      .new(key: 'name', prop: 'title', title: '名称', width: 208, initialSortAscending: true),
      .new(key: 'kind', prop: 'kind', title: '类型', width: 90, initialSortAscending: true),
      .new(key: 'size', prop: 'size', title: '大小 (KB)', width: 112, initialSortAscending: true, align: .right),
    ],
  );
  int _folder = -1;
  final _name = ValueNotifier('');
  double _extent = 168;

  @override
  void dispose() {
    _tree.dispose();
    _name.dispose();
    _table.dispose();
    super.dispose();
  }

  void _select(int folder) {
    if (_folder == folder) return;
    _tree.selectedKey = folder;
    _name.value = '';
    _table.currentRowKey = null;
    _table.update(data: folder < 0 ? _rows : _rows.where((r) => r['folder'] == folder));
    setState(() => _folder = folder);
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final compact = MediaQuery.sizeOf(context).width < 500;
    final dark = ThemeModeProvider.isDark(context);
    final paper = Color(dark ? 0xff202020 : 0xffffffff);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        Div(
          style: .new(bgColor: paper, padding: const .symmetric(horizontal: 4)),
          child: WinBreadcrumb(
            items: [
              .new(
                label: '全部文件',
                icon: const WinStockIcon(.folderFull),
                onPressed: () => _select(-1),
                children: [
                  for (var i = 0; i < _names.length; i++)
                    .new(title: _names[i], selected: _folder == i, onPressed: () => _select(i)),
                ],
              ),
              if (_folder >= 0)
                .new(label: _names[_folder], icon: WinStockIcon(_icons[_folder]), onPressed: () => _select(_folder)),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final stacked = compact || box.maxWidth < 438 * scale;
            return Div(
              style: .new(
                height: stacked ? 468 : 281,
                border: .all(borderColor: .new(dark ? 0xff555555 : 0xffadadad)),
                options: WinComponents.nativeLines,
                bgColor: paper,
              ),
              child: WinSplitView(
                axis: stacked ? .vertical : .horizontal,
                minimum: 110,
                minimumRemaining: 194,
                extent: _extent,
                resetExtent: 168,
                onChanged: (v) => setState(() => _extent = v),
                pane: Div(
                  style: .new(vars: {Tokens.tree: WinTreeThemeData(rowHeight: 24 * scale)}),
                  child: Tree(
                    controller: _tree,
                    event: .new(onSelected: (node) => _select(node.value as int)),
                  ),
                ),
                child: Div(
                  style: .new(
                    vars: {
                      Tokens.table: WinTableThemeData(
                        styleBuilder: (skin) => skin.copyWith(rowHeight: 24 * scale, headerHeight: 29 * scale),
                      ),
                    },
                  ),
                  child: Table(
                    controller: _table,
                    event: .new(onCurrentChanged: (row) => _name.value = row?['title'] as String? ?? ''),
                  ),
                ),
              ),
            );
          },
        ),
        ValueListenableBuilder(
          valueListenable: _name,
          builder: (context, title, _) => DemoLine('${_table.data.length} 个项目    $title'),
        ),
        const Text('单击表头排序，拖动列边缘调整列宽。双击分隔条还原窗格。'),
      ],
    );
  }
}
