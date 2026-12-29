part of 'index.dart';

/// 标题固定，只有正文滚动。收起按钮和两侧工具栏复用同一个切换入口。
class _Panel extends StatelessWidget {
  const _Panel({
    super.key,
    required this.tool,
    required this.onHide,
    required this.session,
    required this.onSession,
    required this.child,
  });

  final _Tool tool;
  final VoidCallback onHide;
  final int session;
  final ValueChanged<int> onSession;
  final Widget child;

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(bgColor: _Ui.panel, clipBehavior: .hardEdge),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Div(
          style: const .new(height: 40, padding: .only(left: 12, right: 5), alignment: .centerLeft),
          child: Row(
            spacing: 8,
            children: [
              Expanded(child: _title()),
              _Action('收起 ${tool.title}', .hide, onHide, key: ValueKey('ide-hide-${tool.dock.name}')),
            ],
          ),
        ),
        Expanded(key: PageStorageKey(tool), child: child),
      ],
    ),
  );

  Widget _title() {
    final title = Div(
      style: const .new(fontWeight: .w600, maxLines: 1, textOverflow: .ellipsis),
      child: tool.title,
    );
    if (tool != .terminal) return title;
    return Scroll(
      primary: false,
      scrollAxis: .horizontal,
      children: [
        Row(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            title,
            for (final (i, name) in _Terminal.sessions.indexed)
              Button(
                onTap: (_) => onSession(i),
                style: .new(
                  height: 28,
                  padding: const .symmetric(horizontal: 8),
                  borderRadius: .circular(6),
                  bgColor: session == i ? _Ui.hover : null,
                  cursor: SystemMouseCursors.click,
                  onHover: const .new(bgColor: _Ui.frame),
                ),
                child: name,
              ),
          ],
        ),
      ],
    );
  }
}

class _Project extends StatefulWidget {
  const _Project({required this.file, required this.onSelect});
  final _File file;
  final ValueChanged<_File> onSelect;

  @override
  State<_Project> createState() => _ProjectState();
}

class _ProjectState extends State<_Project> {
  final _closed = <String>{};

  /// 每个目录后紧跟其子树，收折时跳到下一个同级或上级节点。
  static const _nodes = <(int, Object)>[
    (0, 'flutter_platform_ui'),
    (1, 'docs'),
    (2, 'analysis_options.yaml'),
    (2, 'pubspec.yaml'),
    (2, 'README.md'),
    (1, 'example'),
    (2, 'main.dart'),
    (1, 'packages'),
    (2, 'core_widgets'),
    (3, 'lib'),
    (4, 'src'),
    (5, 'base_widgets'),
    (6, 'navigation'),
    (7, 'layout'),
    (8, _File.app),
    (8, _File.bottom),
    (8, _File.library),
    (7, _File.scaffold),
    (3, 'pubspec.yaml'),
    (1, 'pubspec.lock'),
    (1, 'README.md'),
  ];

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    int? skip;
    for (final (index, (depth, item)) in _nodes.indexed) {
      if (skip != null && depth > skip) continue;
      final file = item is _File ? item : null;
      final name = file?.name ?? item.toString();
      final folder = index + 1 < _nodes.length && _nodes[index + 1].$1 > depth;
      final closed = _closed.contains(name);
      skip = closed ? depth : null;
      final selected = file == widget.file;
      rows.add(
        Div(
          key: ValueKey(index),
          style: .new(
            height: 24,
            alignment: .centerLeft,
            margin: const .symmetric(horizontal: 4),
            padding: .only(left: 4 + 10.0 * depth),
            borderRadius: .circular(4),
            bgColor: selected ? const .new(0xff2b4678) : null,
            onHover: const .new(bgColor: _Ui.hover),
          ),
          event: folder || file != null
              ? Button.wrapEvent(
                  onTap: (_) {
                    if (file != null) {
                      widget.onSelect(file);
                    } else {
                      setState(() => closed ? _closed.remove(name) : _closed.add(name));
                    }
                  },
                )
              : null,
          child: Row(
            spacing: 5,
            children: [
              if (folder) (closed ? _Glyph.chevron : _Glyph.down).draw(12) else const Div(style: .new(width: 12)),
              if (folder)
                _Glyph.folder.draw(15, depth < 2 ? _Ui.link : _Ui.icon)
              else if (name.endsWith('.dart'))
                _Preview.dartIcon
              else
                _Glyph.file.draw(14, _Ui.muted),
              Expanded(
                child: Div(style: _Ui.oneLine, child: name),
              ),
            ],
          ),
        ),
      );
    }
    return Scroll(
      primary: false,
      builder: (context, viewport) => Padding(padding: const .symmetric(vertical: 6), child: viewport),
      children: rows,
    );
  }
}

class _Notifications extends StatelessWidget {
  const _Notifications({required this.cleared, required this.onClear});
  final bool cleared;
  final VoidCallback onClear;

  static const _events = [
    ('Pushed 2 commits to origin/dev', '2:58'),
    ("Workspace associated with branch 'dev' has been restored", '1:30'),
    ('Checked out dev', '1:29'),
    ('Reset successful', '1:21'),
    ('Checked out new branch temp from dev', '1:21'),
    ('Pushed 2 commits to origin/dev', '1:21'),
    ('Undo commit successful', '1:17'),
    ('Build completed', '0:47'),
  ];

  @override
  Widget build(BuildContext context) {
    if (cleared) {
      return const Center(
        child: Div(
          style: .new(color: _Ui.muted),
          child: 'No notifications',
        ),
      );
    }
    return Scroll(
      primary: false,
      builder: (context, viewport) => Padding(padding: const .all(8), child: viewport),
      spacing: 8,
      children: [
        Row(
          children: [
            const Expanded(
              child: Div(
                style: .new(color: _Ui.muted, padding: .only(left: 6), fontSize: 12),
                child: 'Timeline',
              ),
            ),
            Button(
              style: const .new(padding: .all(6), color: _Ui.link, cursor: SystemMouseCursors.click),
              onTap: (_) => onClear(),
              child: 'Clear all',
            ),
          ],
        ),
        for (final (message, time) in _events)
          Div(
            style: const .new(padding: .all(11), bgColor: _Ui.surface, borderRadius: .all(.circular(7))),
            child: Row(
              crossAxisAlignment: .start,
              spacing: 8,
              children: [
                _Glyph.info.draw(16, _Ui.link),
                Expanded(child: Div(child: message)),
                Div(
                  style: const .new(fontSize: 11, color: _Ui.muted),
                  child: time,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Terminal extends StatelessWidget {
  const _Terminal(this.session);
  final int session;
  static const sessions = ['Local', 'docs'];

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(bgColor: _Ui.code),
    child: Scroll(
      key: PageStorageKey(session),
      primary: false,
      builder: (context, viewport) => Padding(padding: const .all(8), child: viewport),
      children: <Widget>[
        if (session == 1) ...[
          const Div(
            style: .new(color: .new(0xff8bbb4c)),
            child: '✓ Built build/web',
          ),
          for (final line in const [
            'Preview assets written to: flutter_platform_ui/docs',
            'el_docs: Building VitePress',
            '✓ building client + server bundles...',
            '✓ rendering pages...',
            'build complete in 7.43s.',
            'PS flutter_platform_ui/docs> dart run el_docs preview',
            'el_docs: Preparing the example project',
            'el_docs: Starting VitePress',
            'el_docs: Running (port: 4173)',
          ])
            Div(style: _Ui.mono, child: line),
          const Div(
            style: _Ui.mono,
            child: [
              'Built site served at ',
              Text('http://localhost:4173/', style: .new(color: _Ui.link)),
            ],
          ),
        ] else ...[
          const Div(style: _Ui.mono, child: 'PS flutter_platform_ui> git status'),
          const Div(style: _Ui.mono, child: 'On branch dev'),
          const Div(style: _Ui.mono, child: 'PS flutter_platform_ui> ▏'),
        ],
      ],
    ),
  );
}

/// 其余工具用只读样本显示各自的上下文，不触发 Git、构建或设备操作。
class _ToolContent extends StatelessWidget {
  const _ToolContent(this.tool, this.file);
  final _Tool tool;
  final _File file;

  @override
  Widget build(BuildContext context) {
    final rows = switch (tool) {
      .commit => ['Changes    1 file', 'performance.dart', 'docs/lib/examples/div'],
      .pulls => ['flutter_platform_ui', 'Open    ·    Author    ·    Label', 'No pull requests matching filters'],
      .devices => ['Connected devices', 'PU110 (mobile)', 'Windows (desktop)', 'Chrome (web)'],
      .structure => [file.name, file.symbol, '  style', '  build(BuildContext context)'],
      .bookmarks => ['Favorites', 'scaffold.dart  :  10', 'app_bar.dart  :  24'],
      .problems => [file.name, 'No problems found'],
      .run => ['docs', 'Launching lib/main.dart on PU110…', 'Connected to the VM Service.'],
      .git => ['dev  ·  origin/dev', 'Updated panel layout', 'Added navigation examples', 'Initial commit'],
      _ => const <String>[],
    };
    return Scroll(
      primary: false,
      builder: (context, viewport) => Padding(padding: const .all(10), child: viewport),
      spacing: 8,
      children: <Widget>[
        for (final (i, text) in rows.indexed)
          Div(
            style: .new(
              padding: const .all(6),
              color: i == 0 ? _Ui.link : _Ui.text,
              bgColor: i == 0 ? _Ui.surface : null,
            ),
            child: text,
          ),
      ],
    );
  }
}
