part of 'app.dart';

/// 搜索命令不会把整个查询换成一个过滤词。键盘输入和功能区按钮可以混合使用。
extension _SearchCommands on _RibbonState {
  List<MenuItem> _filters(FileSearchField field, Map<String, String> choices) {
    final value = field.read(model.query);
    void apply(String? value) {
      final next = field.replace(model.query, value);
      model.search(next.isEmpty ? '*' : next);
      owner.session.rememberFileSearch(model.query);
    }

    return [
      MenuItem(title: '任意${field.label}', selected: value == null, onPressed: () => apply(null)),
      const MenuItem.divider(),
      for (final c in choices.entries)
        MenuItem(title: c.value, selected: value == c.key, onPressed: () => apply(c.key)),
    ];
  }

  List<Widget> _searchCommands() {
    final recent = owner.session.fileSearchHistory;
    final item = commands.single;
    final canLocate = item?.parent != null && !model.trash;
    return [
      _group('位置', [
        _big('此电脑', .monitor, () {
          final term = model.query;
          model.navigate(fs.computer);
          model.search(term);
        }, selected: model.folder == fs.computer),
        _stack([
          _small('当前文件夹', .folder, () => model.refine(recursive: false), selected: !model.visit.recursive),
          _small('所有子文件夹', .newFolder, () => model.refine(recursive: true), selected: model.visit.recursive),
          _small('再次搜索', .refresh, model.refresh),
        ]),
      ]),
      _group('优化', [
        _big(
          '修改日期',
          .calendar,
          null,
          items: _filters(.modified, {
            for (final label in const ['今天', '昨天', '本周', '上周', '本月', '上月', '今年', '去年']) label: label,
          }),
        ),
        _big(
          '种类',
          .tiles,
          null,
          items: _filters(.kind, {
            for (final label in const ['文件夹', '文档', '文本', '图片', '应用程序', '快捷方式', '压缩文件']) label: label,
          }),
        ),
        _big(
          '大小',
          .details,
          null,
          items: _filters(.size, {for (final b in FileSizeBand.values) b.label: '${b.label} (${b.range})'}),
        ),
        _big(
          '扩展名',
          .document,
          null,
          items: _filters(.extension, {
            for (final ext in const ['txt', 'md', 'docx', 'xlsx', 'pptx', 'jpg', 'png', 'pdf', 'zip']) ext: '.$ext',
          }),
        ),
      ]),
      _group('选项', [
        _big(
          '最近的\n搜索',
          .recent,
          null,
          items: [
            for (final term in recent)
              MenuItem(
                title: term,
                onPressed: () {
                  model.search(term);
                  owner.session.rememberFileSearch(term);
                },
              ),
            if (recent.isNotEmpty) ...[
              const MenuItem.divider(),
              MenuItem(
                title: '清除搜索历史记录',
                onPressed: () {
                  recent.clear();
                  model.refresh();
                },
              ),
            ],
          ],
        ),
        _big(
          '高级选项',
          .settings,
          null,
          items: [
            MenuItem(
              title: '文件内容',
              selected: model.visit.contents,
              onPressed: () => model.refine(contents: !model.visit.contents),
            ),
            MenuItem(
              title: '隐藏的项目',
              selected: prefs.showHidden,
              onPressed: () => prefs.update((p) => p.showHidden = !p.showHidden),
            ),
            const MenuItem.divider(),
            MenuItem(title: '更改索引位置', onPressed: () => _settings('indexing')),
          ],
        ),
        _big('打开文件\n所在的位置', .folder, canLocate ? () => owner.locate(item!) : null),
      ]),
      _group('关闭', [_big('关闭搜索', .close, () => model.search(''), color: const Color(0xffd93226))]),
    ];
  }
}
