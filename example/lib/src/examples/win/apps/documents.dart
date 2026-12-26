part of '../index.dart';

class _Editor extends StatefulWidget {
  const _Editor(this.entry, this.apps);
  final _Entry entry;
  final _Programs apps;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  static const _files = <_Entry, (String, String)>{
    .document: (
      '说明.txt',
      '欢迎使用 Win10 桌面\n\n双击图标打开应用，单击任务栏按钮最小化或恢复。\n拖动标题栏到屏幕边缘可分屏。\n\n在 el_example 中可以体验 base_widgets 组件。',
    ),
    .code: (
      'main.dart',
      "import 'package:core_widgets/flutter_widgets.dart';\n\nvoid main() {\n  runApp(const MainApp());\n}",
    ),
    .studio: ('Program.cs', 'using System;\n\nConsole.WriteLine("Hello, Windows!");'),
    .webstorm: (
      'index.html',
      '<!doctype html>\n<html lang="zh-CN">\n  <title>base_widgets</title>\n  <h1>Hello, Web</h1>\n</html>',
    ),
    .word: ('文档 1', '工作计划\n\n一、项目进展\n\n二、下一步安排\n'),
    .mail: ('新邮件 · 本地草稿', '收件人：\n主题：\n\n'),
    .notepad: ('无标题.txt', ''),
  };
  late final _file = _files[widget.entry]!;
  late final _text = TextEditingController(text: widget.apps.drafts[widget.entry] ?? _file.$2);
  final _focus = FocusNode();
  double _size = 14;
  bool _bold = false;

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = const {_Entry.code, _Entry.webstorm, _Entry.studio}.contains(widget.entry);
    final color = code ? const Color(0xffdadada) : _ink;
    return _workspace(
      [
        Div(
          style: const Style(alignment: .center, padding: EdgeInsets.symmetric(horizontal: 10)),
          child: _label(_file.$1),
        ),
        _action('A−', () => setState(() => _size = math.max(10, _size - 2))),
        _action('A+', () => setState(() => _size = math.min(32, _size + 2))),
        _action('粗体', () => setState(() => _bold = !_bold), active: _bold),
        if (code) _action('打开组件展厅', () => widget.apps.open(.flutter)),
      ],
      Div(
        style: Style(
          bgColor: code ? const Color(0xff1e1e1e) : const Color(0xffffffff),
          padding: const EdgeInsets.all(12),
        ),
        child: EditableText(
          controller: _text,
          focusNode: _focus,
          autofocus: true,
          expands: true,
          minLines: null,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          style: flutter.TextStyle(
            fontFamily: code ? 'Consolas' : 'Segoe UI',
            fontFamilyFallback: const ['Microsoft YaHei UI'],
            fontSize: _size,
            fontWeight: _bold ? FontWeight.w700 : FontWeight.w400,
            color: color,
            height: 1.5,
          ),
          cursorColor: color,
          selectionColor: const Color(0x663b99fc),
          backgroundCursorColor: _muted,
          onChanged: (text) => widget.apps.drafts[widget.entry] = text,
        ),
      ),
    );
  }
}

class _Photo extends StatefulWidget {
  const _Photo(this.entry);
  final _Entry entry;
  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  BoxFit _fit = BoxFit.contain;
  @override
  Widget build(BuildContext context) => _workspace(
    [
      if (widget.entry == _Entry.camera) const Text('离线取景 · 示例图片'),
      for (final (fit, label) in const [(BoxFit.contain, '适应窗口'), (BoxFit.cover, '填充'), (BoxFit.none, '原始尺寸')])
        _action(label, () => setState(() => _fit = fit), active: _fit == fit),
    ],
    Div(
      style: Style(
        bgColor: _ink,
        clipBehavior: .hardEdge,
        backgroundImage: DecorationImage(image: const AssetImage('assets/desktop.jpg'), fit: _fit),
      ),
      child: widget.entry == _Entry.camera
          ? const Div(
              style: Style(alignment: .center, color: Color(0xffffffff), fontSize: 32),
              child: '＋',
            )
          : null,
    ),
  );
}

class _Sheet extends StatefulWidget {
  const _Sheet();
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  final _rows = <String, int>{'键盘': 2, '鼠标': 3, '显示器': 1, '数据线': 4};
  @override
  Widget build(BuildContext context) => Scroll(
    children: [
      _heading('工作簿 1', detail: '设备清单  ·  数量'),
      for (final row in _rows.entries)
        Div(
          style: const Style(
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: 10),
            alignment: .centerLeft,
            border: Border.all(borderColor: Color(0xffdfdfdf)),
          ),
          child: Row(
            spacing: 6,
            children: [
              Expanded(child: _label(row.key)),
              _action('−', () => setState(() => _rows[row.key] = math.max(0, row.value - 1))),
              _label('${row.value}'),
              _action('+', () => setState(() => _rows[row.key] = row.value + 1)),
            ],
          ),
        ),
      _heading('合计  ${_rows.values.fold<int>(0, (a, b) => a + b)}', detail: '=SUM(B2:B5)'),
    ],
  );
}

class _Slides extends StatefulWidget {
  const _Slides();
  @override
  State<_Slides> createState() => _SlidesState();
}

class _SlidesState extends State<_Slides> {
  int _index = 0;
  static const _pages = [
    ('base_widgets', '使用 Flutter 构建桌面交互'),
    ('窗口管理', '拖动 · 分屏 · 焦点恢复'),
    ('桌面交互', '框选 · 右键菜单 · 键盘导航'),
  ];
  @override
  Widget build(BuildContext context) => _workspace(
    [
      _action('上一页', () => setState(() => _index = (_index - 1) % _pages.length)),
      _action('下一页', () => setState(() => _index = (_index + 1) % _pages.length)),
      Text('${_index + 1} / ${_pages.length}'),
    ],
    Div(
      style: const Style(alignment: .center, bgColor: Color(0xff9b3821), padding: EdgeInsets.all(8)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            _label(_pages[_index].$1, size: 34, bold: true, color: const Color(0xffffffff)),
            _label(_pages[_index].$2, size: 18, color: const Color(0xffffffff)),
          ],
        ),
      ),
    ),
  );
}
