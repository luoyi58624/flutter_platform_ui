import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 写字板的输入、格式、选区和历史都属于同一个编辑器，不用重建正文同步工具栏。
class const RichSample({super.key}) extends StatefulWidget {
  @override
  State<RichSample> createState() => _RichSample();
}

class _RichSample extends State<RichSample> {
  static const _effects = <WinTextEffect, (String, String)>{
    .bold: ('B', '加粗 (Ctrl+B)'),
    .italic: ('I', '倾斜 (Ctrl+I)'),
    .underline: ('U', '下划线 (Ctrl+U)'),
    .strikeThrough: ('S', '删除线'),
  };
  static const _body =
      '秋日骑行计划\n\n周六 08:30　北湖公园东门\n'
      '沿湖骑行 18 公里，在白鹭洲休息。午餐后原路返回。\n\n'
      '出发前检查轮胎和车灯，带好头盔、雨衣和饮用水。';
  final _key = GlobalKey<WinRichEditBoxState>();
  final _focus = FocusNode();
  final _revision = ValueNotifier(0);

  @override
  void dispose() {
    _focus.dispose();
    _revision.dispose();
    super.dispose();
  }

  void _command(void Function(WinRichEditBoxState) action) {
    final state = _key.currentState;
    if (state == null) return;
    action(state);
    _focus.requestFocus();
  }

  Future<void> _choose() async {
    final field = _key.currentState;
    if (field == null) return;
    final format = await WinFontDialog.show(context, initial: field.currentFormat);
    if (!mounted) return;
    if (format != null) field.formatSelection((_) => format);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _revision,
    child: Div(
      style: .new(
        height: 250,
        options: WinComponents.nativeLines,
        border: .all(borderColor: .new(ThemeModeProvider.isDark(context) ? 0xff666666 : 0xffadadad)),
      ),
      child: SizedBox.expand(
        child: WinRichEditBox(
          key: _key,
          focusNode: _focus,
          value: _body,
          initialRuns: const [
            .new(0, 6, .new(bold: true, size: 23)),
            .new(8, 16, .new(bold: true, color: .new(0xff1485d4))),
          ],
          style: const .new(padding: .all(14), fontSize: 16, lineHeight: 1.45),
          onFormattingChanged: () => _revision.value++,
        ),
      ),
    ),
    builder: (context, _, document) {
      final field = _key.currentState;
      final format = field?.currentFormat ?? const WinTextFormat();
      final size = (format.size ?? 16) * .75;
      final points = size == size.round() ? size.round().toString() : size.toStringAsFixed(2);
      return Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        spacing: 10,
        children: [
          Wrap(
            crossAxisAlignment: .center,
            runSpacing: 4,
            spacing: 3,
            children: [
              WinCommandButton(
                key: const ValueKey('rich-undo'),
                tooltip: '撤销 (Ctrl+Z)',
                semanticLabel: '撤销',
                width: 30,
                onPressed: field?.canUndo == true ? () => _command((s) => s.undo()) : null,
                child: const WinIcon(.undo),
              ),
              WinCommandButton(
                key: const ValueKey('rich-redo'),
                tooltip: '重做 (Ctrl+Y)',
                semanticLabel: '重做',
                width: 30,
                onPressed: field?.canRedo == true ? () => _command((s) => s.redo()) : null,
                child: const WinIcon(.redo),
              ),
              for (final effect in _effects.entries)
                WinCommandButton(
                  key: ValueKey(effect.key),
                  tooltip: effect.value.$2,
                  semanticLabel: effect.value.$2,
                  width: 32,
                  selected: format.has(effect.key),
                  onPressed: () => _command((s) => s.toggle(effect.key)),
                  child: Text(
                    effect.value.$1,
                    style: const WinTextFormat()
                        .withEffect(effect.key, true)
                        .style
                        .copyWith(fontFamily: 'Times New Roman', fontSize: 16),
                  ),
                ),
              WinCommandButton(key: const ValueKey('rich-font'), onPressed: _choose, child: '字体…'),
              WinCommandButton(
                key: const ValueKey('rich-select'),
                onPressed: () => _command((s) => s.selectAll()),
                child: '全选',
              ),
              WinCommandButton(
                key: const ValueKey('rich-clear'),
                onPressed: () => _command((s) => s.clearFormat()),
                child: '清除格式',
              ),
            ],
          ),
          document!,
          DemoLine(
            '${format.family ?? 'Microsoft YaHei UI'}    $points 磅    ·    ${field?.selection.isCollapsed != false ? '插入' : '选区'}',
          ),
        ],
      );
    },
  );
}

/// 字体候选常驻，字体对话框仅在确认时提交，预览与写字板共用字符格式。
class const FontSample({super.key}) extends StatefulWidget {
  @override
  State<FontSample> createState() => _FontSample();
}

class _FontSample extends State<FontSample> {
  static const _default = WinTextFormat(family: 'Microsoft YaHei UI', size: 24);
  static const _examples = ['湖畔的清晨', 'Aa Bb Cc 123', 'The quick brown fox', '清晨 08:30  Morning'];
  static final _options = <SelectOption<String>>[
    for (final family in WinFontDialog.families)
      .new(
        value: family,
        label: Text(
          family,
          style: .new(fontFamily: family, maxLines: 1, textOverflow: .ellipsis),
        ),
      ),
  ];
  WinTextFormat _style = _default;
  String _query = _default.family!;
  String _sample = _examples.first;

  void _apply(WinTextFormat format) => setState(() {
    _style = format;
    _query = format.family!;
  });

  Future<void> _choose() async {
    final next = await WinFontDialog.show(context, initial: _style);
    if (mounted && next != null) _apply(next);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoPair(
        Column(
          crossAxisAlignment: .stretch,
          spacing: 5,
          children: [
            const Text('字体名称'),
            WinSimpleComboBox(
              value: _query,
              options: _options,
              height: 200,
              semanticLabel: '字体名称',
              onChanged: (v) => setState(() {
                _query = v;
                final name = WinFontDialog.families.where((n) => n.toLowerCase() == v.toLowerCase()).firstOrNull;
                if (name != null) _style = _style.withFont(name, _style.size);
              }),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            const Text('预览文字'),
            WinComboBox<String>(
              value: _sample,
              options: [for (final name in _examples) .new(value: name)],
              onChanged: (v) {
                if (v != null) setState(() => _sample = v);
              },
            ),
            Div(
              style: .new(
                height: 125,
                bgColor: .new(ThemeModeProvider.isDark(context) ? 0xff161616 : 0xffffffff),
                options: WinComponents.nativeLines,
                border: .all(borderColor: const .new(0xff999999)),
                padding: const .all(10),
                alignment: .center,
              ),
              child: FittedBox(
                fit: .scaleDown,
                child: Text(_sample, key: const ValueKey('font-sample'), style: _style.style),
              ),
            ),
            DemoLine('${_style.family}   ·   ${(_style.size! * .75).toStringAsFixed(1)} 磅'),
          ],
        ),
      ),
      DemoCommands([
        WinButton(key: const ValueKey('font-open'), onTap: (_) => _choose(), child: '选择字体…'),
        WinButton(key: const ValueKey('font-default'), onTap: (_) => _apply(_default), child: '恢复默认值'),
      ]),
    ],
  );
}
