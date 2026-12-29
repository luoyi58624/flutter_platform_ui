part of 'index.dart';

enum _File {
  library('index.dart', 'Library'),
  bottom('bottom_tab_bar.dart', 'BottomTabBar'),
  app('app_bar.dart', 'AppBar'),
  scaffold('scaffold.dart', 'Scaffold');

  const _File(this.name, this.symbol);
  final String name, symbol;
}

/// 预览和项目树共用文件选择。不接入编辑器、文件系统或真实命令。
class _Preview extends StatelessWidget {
  const _Preview({required this.file, required this.onSelect});

  final _File file;
  final ValueChanged<_File> onSelect;

  static const dartIcon = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="M1 6 6 1h6l3 3v10H9Z" fill="#40b9e8"/>'
    '<path d="M1 6h6l8 8H9l-8-4Z" fill="#1681c0"/><path d="M1 6l4 8h4Z" fill="#005993"/></svg>',
    size: 15,
  );

  @override
  Widget build(BuildContext context) => Div(
    key: const ValueKey('ide-preview'),
    style: const .new(bgColor: _Ui.code, clipBehavior: .hardEdge),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Div(
          style: const .new(height: 40, alignment: .centerLeft, bgColor: _Ui.panel, padding: .symmetric(horizontal: 6)),
          child: LayoutBuilder(
            builder: (context, box) {
              // 窄列先收起未选中的页签，当前文件始终可见。
              final count = (box.maxWidth / 117).floor().clamp(1, _File.values.length);
              final first = (file.index - count + 1).clamp(0, _File.values.length - count);
              return Row(
                spacing: 3,
                children: [
                  for (final tab in _File.values.skip(first).take(count))
                    Flexible(
                      child: Button(
                        key: ValueKey('ide-tab-${tab.name}'),
                        onTap: (_) => onSelect(tab),
                        style: .new(
                          height: 29,
                          padding: const .symmetric(horizontal: 9),
                          cursor: SystemMouseCursors.click,
                          bgColor: tab == file ? _Ui.frame : null,
                          border: tab == file ? const .all(borderColor: .new(0xff44484e)) : null,
                          borderRadius: .circular(6),
                          onHover: const .new(bgColor: _Ui.hover),
                        ),
                        child: Row(
                          mainAxisSize: .min,
                          spacing: 6,
                          children: [
                            dartIcon,
                            Flexible(
                              child: Div(style: _Ui.oneLine, child: tab.name),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        Expanded(
          child: Div(
            style: _Ui.mono,
            child: Scroll(
              key: PageStorageKey(file),
              primary: false,
              children: [
                for (final (index, line) in _source.indexed)
                  Div(
                    style: .new(height: 21, bgColor: index == 9 ? const .new(0xff333334) : null),
                    child: Row(
                      crossAxisAlignment: .stretch,
                      children: [
                        Div(
                          style: const .new(
                            width: 46,
                            alignment: .centerRight,
                            padding: .only(right: 12),
                            color: .new(0xff777d87),
                          ),
                          child: '${index + 1}',
                        ),
                        Expanded(
                          child: Text(
                            line,
                            style: const .new(
                              padding: .only(left: 10),
                              alignment: .centerLeft,
                              maxLines: 1,
                              softWrap: false,
                              clipBehavior: .hardEdge,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Div(
          style: const .new(height: 23, alignment: .centerLeft, padding: .only(left: 12), fontSize: 12),
          child: [
            const Text('ⓒ  ', style: .new(color: _Ui.link)),
            file.symbol,
          ],
        ),
      ],
    ),
  );

  List<Object> get _source {
    const keyword = Style(color: .new(0xffd28b50));
    const comment = Style(color: .new(0xff6c9959), fontStyle: .italic);
    const field = Style(color: .new(0xffae8abe));
    if (file == .library) {
      return [
        const Text('/// 导出页面布局组件。', style: comment),
        for (final tab in _File.values.skip(1))
          [const Text('export ', style: keyword), Text("'${tab.name}'", style: comment), ';'],
      ];
    }
    return [
      for (final library in [
        'dart:math',
        'package:core_widgets/cores.dart',
        'package:core_widgets/flutter_widgets.dart',
        'package:core_widgets/style.dart',
      ])
        [const Text('import ', style: keyword), Text("'$library'", style: comment), ';'],
      '',
      const Text('/// 页面布局与面板。', style: comment),
      Text('/// ${file.symbol} 的外观由父级样式和传入内容共同决定。', style: comment),
      [const Text('class const ', style: keyword), '${file.symbol}({'],
      [const Text('  super', style: keyword), '.key,'],
      '',
      const Text('  /// 当前组件的样式。', style: comment),
      const [Text('  final ', style: keyword), 'Style? ', Text('style', style: field), ','],
      for (final (label, name) in switch (file) {
        .scaffold => [('页栏', 'appBar'), ('正文', 'body'), ('底栏', 'footer')],
        .app => [('导航按钮', 'leading'), ('标题', 'title'), ('操作区', 'actions')],
        _ => [('当前选项', 'selected'), ('图标', 'icon'), ('标签', 'label')],
      }) ...[
        '',
        Text('  /// $label。', style: comment),
        [const Text('  final ', style: keyword), 'Widget? ', Text(name, style: field), ','],
      ],
      '}) extends StatelessWidget {',
      '  @override',
      '  Widget build(BuildContext context) => Div(',
      '    style: style,',
      '    child: ${file == .scaffold
          ? 'body'
          : file == .app
          ? 'title'
          : 'label'},',
      '  );',
      '}',
    ];
  }
}
