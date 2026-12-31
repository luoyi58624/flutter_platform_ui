part of 'index.dart';

abstract final class _Ui {
  static const frame = Color(0xff25272b);
  static const panel = Color(0xff191b1d);
  static const surface = Color(0xff222427);
  static const code = Color(0xff2b2b2b);
  static const text = Color(0xffd5d9e1);
  static const icon = Color(0xffbfc4ce);
  static const muted = Color(0xff9199a7);
  static const hover = Color(0xff383b40);
  static const blue = Color(0xff3672df);
  static const link = Color(0xff7aa7fa);
  static const oneLine = Style(maxLines: 1, textOverflow: .ellipsis);
  static const mono = Style(
    fontFamily: 'Consolas',
    fontFamilyFallback: ['Menlo', 'monospace', 'Microsoft YaHei'],
    lineHeight: 1.48,
  );
}

/// 仅使用本地矢量路径，示例不依赖图标字体或网络。
enum _Glyph {
  back('M20 12H4m7-7-7 7 7 7'),
  folder('M2 7V5q0-1 1-1h6l3 3h9q1 0 1 1v11q0 1-1 1H3q-1 0-1-1Z'),
  commit('M2 12h6m8 0h6M8 12a4 4 0 1 0 8 0a4 4 0 1 0-8 0'),
  pull(
    'M5 8v8M15 5h2q2 0 2 3v8m-4-14-3 3 3 3M3 5a2 2 0 1 0 4 0a2 2 0 1 0-4 0M3 18a2 2 0 1 0 4 0a2 2 0 1 0-4 0M17 18a2 2 0 1 0 4 0a2 2 0 1 0-4 0',
  ),
  play('M6 4v16l14-8Z'),
  alert('M12 7v6m0 3v.5M3 12a9 9 0 1 1 18 0a9 9 0 1 1-18 0'),
  terminal('M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2ZM6 9l3 3-3 3m6 0h5'),
  branch('M6 3v13m0-1c0-7 12-2 12-8M4 18a2 2 0 1 0 4 0a2 2 0 1 0-4 0M16 5a2 2 0 1 0 4 0a2 2 0 1 0-4 0'),
  bell('M5 10a7 7 0 1 1 14 0q0 4 2 7H3q2-3 2-7Zm4 10q3 3 6 0'),
  phone('M7 2h10q2 0 2 2v16q0 2-2 2H7q-2 0-2-2V4q0-2 2-2ZM11 5h2m-2 14h2'),
  tree('M3 3h6v5H3zM6 8v11h6M6 12h6m0-2h8v4h-8zm0 7h8v4h-8z'),
  bookmark('M5 21V4q0-2 2-2h10q2 0 2 2v17l-7-5Z'),
  hide('M4 12h16'),
  expand('M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6'),
  restore('M3 3h18v18H3zM3 16h18M9 3v13m7-13v13'),
  chevron('M9 5l7 7-7 7'),
  down('M5 9l7 7 7-7'),
  file('M5 2h9l5 5v15H5zM14 2v6h5'),
  info('M12 11v5m0-9v.5M2 12a10 10 0 1 1 20 0a10 10 0 1 1-20 0');

  const _Glyph(this.path);
  final String path;

  Icon draw([double size = 18, Color? color]) => Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="$path" fill="none" stroke="currentColor" '
    'stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    size: size,
    color: color,
  );
}

/// 工具栏和面板标题共用的 Div 按钮，保留键盘激活、展开状态和悬停提示。
class _Action extends StatelessWidget {
  const _Action(
    this.label,
    this.icon,
    this.onTap, {
    super.key,
    this.active = false,
    this.open,
    this.placement = .bottom,
  });

  final String label;
  final _Glyph icon;
  final VoidCallback onTap;
  final bool active;
  final bool? open;
  final PopupPlacement placement;
  static const size = 30.0;

  @override
  Widget build(BuildContext context) {
    final fill = active
        ? _Ui.blue
        : open == true
        ? const Color(0xff44484e)
        : null;
    final glyph = icon.draw(
      18,
      open == true
          ? const .new(0xffffffff)
          : icon == .play && open == null
          ? const .new(0xff61b879)
          : _Ui.icon,
    );
    return Tooltip(
      message: label,
      placement: placement,
      style: const .new(bgColor: _Ui.hover, color: _Ui.text, fontSize: 12),
      child: Button(
        semanticLabel: label,
        onTap: (_) => onTap(),
        style: .new(
          width: size,
          height: size,
          alignment: .center,
          borderRadius: .circular(6),
          cursor: SystemMouseCursors.click,
          bgColor: fill,
          onHover: .new(bgColor: active ? _Ui.blue : _Ui.hover),
          onFocusVisible: const .new(border: .all(borderColor: _Ui.link)),
        ),
        child: open == null
            ? glyph
            : Div(
                semantics: .new(expanded: open),
                child: glyph,
              ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.right, required this.visible, required this.active, required this.onToggle});

  static const width = 42.0;
  final bool right;
  final Map<_Dock, _Tool> visible;
  final _Tool? active;
  final ValueChanged<_Tool> onToggle;

  @override
  Widget build(BuildContext context) {
    const spacing = 8.0;
    final count = _Tool.values.where((tool) => (tool.dock == .right) == right).length;
    final minHeight = count * (_Action.size + spacing) - spacing;
    Widget group(_Dock dock) => Column(
      mainAxisSize: .min,
      spacing: spacing,
      children: [
        for (final tool in _Tool.values)
          if (tool.dock == dock)
            _Action(
              tool.title,
              tool.icon,
              () => onToggle(tool),
              key: ValueKey('ide-tool-${tool.name}'),
              active: active == tool,
              open: visible[dock] == tool,
              placement: right ? .left : .right,
            ),
      ],
    );

    return Div(
      style: const .new(width: width, padding: .symmetric(vertical: 3)),
      child: LayoutBuilder(
        builder: (context, box) => Scroll(
          primary: false,
          children: [
            Div(
              style: .new(width: width, height: math.max(minHeight, box.maxHeight), alignment: .topCenter),
              child: Column(
                mainAxisAlignment: .spaceBetween,
                children: [group(right ? .right : .left), if (!right) group(.bottom)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.width, required this.hidden, required this.onToggle, required this.onToggleAll});

  final double width;
  final bool hidden;
  final ValueChanged<_Tool> onToggle;
  final VoidCallback onToggleAll;

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      height: 44,
      alignment: .centerLeft,
      padding: .symmetric(horizontal: 6),
      gradient: LinearGradient(angle: 90, colors: [.new(0xff244041), _Ui.frame], stops: [0, .53]),
    ),
    child: Row(
      spacing: 9,
      children: [
        _Action('返回上一页', .back, () => Navigator.of(context).pop(), key: const ValueKey('back')),
        const Div(
          style: .new(
            width: 23,
            height: 23,
            alignment: .center,
            borderRadius: .all(.circular(5)),
            fontWeight: .w600,
            fontSize: 11,
            color: .new(0xffffffff),
            bgColor: .new(0xff219d9f),
          ),
          child: 'FU',
        ),
        Expanded(
          child: Row(
            spacing: 20,
            children: [
              const Flexible(
                child: Div(style: _Ui.oneLine, child: 'flutter_platform_ui'),
              ),
              if (width >= 630) ...[_Glyph.branch.draw(17), const Div(child: 'dev')],
            ],
          ),
        ),
        if (width >= 850) ...[
          _Glyph.phone.draw(17, _Ui.link),
          const Div(
            style: .new(margin: .only(right: 22)),
            child: 'PU110 (mobile)',
          ),
        ],
        if (width >= 490) ...[_Glyph.terminal.draw(16), const Div(child: 'docs')],
        _Action('Run docs', .play, () => onToggle(.run)),
        _Action(
          hidden ? '恢复面板' : '隐藏所有面板',
          hidden ? .restore : .expand,
          onToggleAll,
          key: const ValueKey('ide-toggle-all'),
        ),
      ],
    ),
  );
}

class _StatusBar extends StatelessWidget {
  const _StatusBar(this.file);
  final _File file;

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(
      height: 27,
      alignment: .centerLeft,
      fontSize: 12,
      color: _Ui.muted,
      padding: .symmetric(horizontal: 12),
    ),
    child: Row(
      spacing: 14,
      children: [
        Expanded(
          child: Div(
            style: _Ui.oneLine,
            child: 'flutter_platform_ui  ›  packages  ›  core_widgets  ›  lib  ›  ${file.name}',
          ),
        ),
        const Div(child: 'UTF-8'),
        const Div(child: '2 spaces'),
      ],
    ),
  );
}
