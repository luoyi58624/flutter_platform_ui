import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 每个文档持有独立的正文模型与编辑器标识。页的保活由 WinDocumentTabs 负责，
/// 切换或拖动页签时不把文字复制进另一个输入框。
class const DocumentSample({super.key}) extends StatefulWidget {
  @override
  State<DocumentSample> createState() => _Documents();
}

class _Page {
  _Page(this.title, String text) : source = .new(text);
  final String title;
  final ValueNotifier<String> source;
  final field = GlobalKey<InputState>();
}

class _Documents extends State<DocumentSample> {
  final _pages = [_Page('本周计划.txt', '本周计划\n\n一、整理文档\n二、确认演示时间\n三、发送会议纪要'), _Page('备忘录.txt', '周五下午 3:00，会议室 2。')];
  late _Page _active = _pages.first;
  int _serial = 1;
  bool _wrap = true;
  bool _readOnly = false;
  int _panel = 0;

  void _add() => setState(() {
    _active = _Page('文档 ${_serial++}.txt', '');
    _pages.add(_active);
  });

  void _close(_Page page) => setState(() {
    final index = _pages.indexOf(page);
    _pages.removeAt(index).source.dispose();
    if (_pages.isEmpty) _pages.add(_Page('文档 ${_serial++}.txt', ''));
    if (_active == page) _active = _pages[index.clamp(0, _pages.length - 1)];
  });

  @override
  void dispose() {
    for (final page in _pages) {
      page.source.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      WinDocumentTabs<_Page>(
        value: _active,
        onChanged: (v) => setState(() => _active = v!),
        onAdd: _add,
        onClose: _close,
        onReorder: (page, index) => setState(() {
          _pages.remove(page);
          _pages.insert(index, page);
        }),
        tabs: [
          for (final page in _pages)
            .new(
              value: page,
              label: page.title,
              child: SizedBox(
                height: 175,
                child: WinTextEditor(
                  key: page.field,
                  modelValue: page.source,
                  placeholder: '在此输入文字',
                  style: .new(softWrap: _wrap),
                  readOnly: _readOnly,
                ),
              ),
            ),
        ],
      ),
      Tabs<int>(
        value: _panel,
        onChanged: (v) => setState(() => _panel = v!),
        tabs: [
          .new(
            value: 0,
            label: '编辑',
            child: DemoCommands([
              Button(onTap: (_) => _active.field.currentState?.selectAll(), child: '全选'),
              Button(disabled: _readOnly, onTap: (_) => _active.field.currentState?.undo(), child: '撤销'),
              Button(disabled: _readOnly, onTap: (_) => _active.field.currentState?.redo(), child: '重做'),
            ]),
          ),
          .new(
            value: 1,
            label: '格式',
            child: DemoCommands([
              Checkbox.toggle(value: _wrap, label: '自动换行', onChanged: (v) => setState(() => _wrap = v)),
              Checkbox.toggle(value: _readOnly, label: '只读', onChanged: (v) => setState(() => _readOnly = v)),
            ]),
          ),
        ],
      ),
      const Text('拖动文档页签排序，按鼠标中键关闭。每份文档都有自己的撤销记录。'),
    ],
  );
}

/// 使用真实命令行编辑、补全、历史和中断；只解释本窗口的四条内置指令。
class const ConsoleSample({super.key}) extends StatefulWidget {
  @override
  State<ConsoleSample> createState() => _Console();
}

class _Console extends State<ConsoleSample> {
  static const _words = ['help', 'echo ', 'ver', 'cls'];
  static const _help = 'help 帮助    ver 版本    echo 文字    cls 清屏';
  final _lines = <String>['Windows 控件 · 命令行演示', _help];
  final _scroll = GlobalKey<ScrollState>();

  void _run(String line) {
    final cmd = line.trim().toLowerCase();
    setState(() {
      if (cmd == 'cls') {
        _lines.clear();
        return;
      }
      _lines.add('Demo> $line');
      _lines.add(switch (cmd) {
        'help' => _help,
        'ver' => 'WinCommandLine · Windows 10 示例',
        'echo' => '',
        _ when cmd.startsWith('echo ') => line.trim().substring(5),
        '^c' => '已中断',
        '' => '',
        _ => '找不到内置命令。请输入 help。',
      });
      if (_lines.length > 80) _lines.removeRange(0, _lines.length - 80);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scroll.currentState?.scrollToEnd();
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      Div(
        style: const .new(
          bgColor: .new(0xff0c0c0c),
          padding: .all(9),
          color: .new(0xffcccccc),
          fontSize: 15,
          lineHeight: 1.35,
        ),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            SizedBox(
              height: 174,
              child: Scroll(key: _scroll, children: [Text(_lines.join('\n'))]),
            ),
            WinCommandLine(
              key: const ValueKey('console-input'),
              prompt: 'Demo> ',
              onCommand: _run,
              onInterrupt: (_) => _run('^C'),
              maxLength: 160,
              complete: (s) => _words.where((w) => w.startsWith(s.trimLeft().toLowerCase())),
            ),
          ],
        ),
      ),
      DemoCommands([
        for (final word in ['help', 'ver', 'echo 你好', 'cls']) Button(child: word, onTap: (_) => _run(word)),
      ]),
      const Text('试试 Tab 补全、上下键浏览历史。命令仅在此窗口演示，不会启动系统程序。'),
    ],
  );
}
