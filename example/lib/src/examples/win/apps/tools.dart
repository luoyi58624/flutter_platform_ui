part of '../index.dart';

/// 只解释示例桌面内置命令，永远不把输入交给系统 Shell。
class _Console extends StatefulWidget {
  const _Console(this.entry, this.apps);
  final _Entry entry;
  final _Programs apps;
  @override
  State<_Console> createState() => _ConsoleState();
}

class _ConsoleState extends State<_Console> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  late final _lines = ['${widget.entry.title}  ·  本地命令演示', '输入 help 查看可用命令'];
  void _submit(String line) {
    final cmd = line.trim();
    _input.clear();
    _focus.requestFocus();
    setState(() {
      if (cmd == 'clear' || cmd == 'cls') {
        _lines.clear();
        return;
      }
      _lines.add('> $cmd');
      _lines.add(switch (cmd) {
        'help' => 'help   ls   date   echo   tasks   clear',
        'dir' || 'ls' => _Entry.desktop.map((e) => e.caption).join('    '),
        'date' => DateTime.now().toString(),
        'tasks' => widget.apps.windows.windows.map((e) => e.title).join('    '),
        _ when cmd.startsWith('echo ') => cmd.substring(5),
        _ => '未知命令，输入 help 查看可用命令',
      });
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ElView(
    style: const ElStyle(
      bgColor: Color(0xff111111),
      fontFamily: 'Consolas',
      padding: EdgeInsets.symmetric(horizontal: 10),
    ),
    child: Column(
      children: [
        Expanded(
          child: ElScroll(
            reverse: true,
            children: [
              for (final line in _lines.reversed)
                ElView(
                  style: const ElStyle(color: Color(0xffededed), lineHeight: 1.5),
                  child: line,
                ),
            ],
          ),
        ),
        ElView(
          style: const ElStyle(height: 34, alignment: .centerLeft),
          child: Row(
            spacing: 8,
            children: [
              _label('>', color: const Color(0xff7de5a2)),
              Expanded(
                child: EditableText(
                  controller: _input,
                  focusNode: _focus,
                  autofocus: true,
                  style: const TextStyle(fontFamily: 'Consolas', fontSize: 14, color: Color(0xffffffff)),
                  cursorColor: const Color(0xffffffff),
                  backgroundCursorColor: _muted,
                  onSubmitted: _submit,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Calendar extends StatefulWidget {
  const _Calendar();
  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  DateTime _month = DateTime.now();
  DateTime _day = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final first = DateTime(_month.year, _month.month);
    void move(int step) => setState(() => _month = DateTime(first.year, first.month + step));
    return _workspace(
      [
        _action('‹', () => move(-1)),
        _action('${first.year} 年 ${first.month} 月', () => setState(() => _month = _day = DateTime.now())),
        _action('›', () => move(1)),
        _action('今天', () => setState(() => _month = _day = DateTime.now())),
      ],
      ElScroll(
        children: [
          Row(
            children: [
              for (final name in '一二三四五六日'.split(''))
                Expanded(
                  child: ElView(
                    style: const ElStyle(height: 30, alignment: .center),
                    child: _label(name, color: _muted),
                  ),
                ),
            ],
          ),
          for (int week = 0; week < 6; week++)
            Row(
              children: [
                for (int i = 0; i < 7; i++)
                  Expanded(child: _cell(DateTime(first.year, first.month, 2 - first.weekday + week * 7 + i))),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(DateTime date) {
    final chosen = _day.year == date.year && _day.month == date.month && _day.day == date.day;
    return ElView(
      style: ElStyle(
        height: 46,
        alignment: .center,
        bgColor: chosen ? _blue : null,
        onHover: const ElStyle(border: ElBorder.all(borderColor: _blue)),
      ),
      event: ElEvent(onTap: (_) => setState(() => _month = _day = date)),
      child: _label(
        '${date.day}',
        color: chosen
            ? const Color(0xffffffff)
            : date.month == _month.month
            ? _ink
            : _muted,
      ),
    );
  }
}

class _Calculator extends StatefulWidget {
  const _Calculator();
  @override
  State<_Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends State<_Calculator> {
  String _display = '0';
  double? _left;
  String? _op;
  bool _replace = true;

  void _press(String key) {
    if (key == 'C' || double.tryParse(_display) == null) {
      _display = '0';
      _left = null;
      _op = null;
      _replace = true;
      if (key == 'C') return;
    }
    if ('0123456789.'.contains(key)) {
      if (_replace) _display = '0';
      _replace = false;
      if (key == '.' && _display.contains('.')) return;
      if (_display.length < 15) _display = _display == '0' && key != '.' ? key : _display + key;
      return;
    }
    final value = double.parse(_display);
    if (key == '⌫') {
      _display = _display.length < 2 || _replace ? '0' : _display.substring(0, _display.length - 1);
      if (_display == '-') _display = '0';
      return;
    }
    if (key == '±') {
      if (value != 0) _display = _display.startsWith('-') ? _display.substring(1) : '-$_display';
      return;
    }
    if (_op != null && !_replace) {
      final result = switch (_op) {
        '+' => _left! + value,
        '−' => _left! - value,
        '×' => _left! * value,
        _ => _left! / value,
      };
      _display = result.isFinite
          ? double.parse(result.toStringAsPrecision(12)).toString().replaceFirst(RegExp(r'\.0$'), '')
          : '无法除以零';
    }
    _replace = true;
    _op = key == '=' ? null : key;
    _left = double.tryParse(_display);
  }

  @override
  Widget build(BuildContext context) => ElView(
    style: const ElStyle(bgColor: Color(0xffe3e3e3), padding: EdgeInsets.all(3)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Expanded(
          flex: 2,
          child: ElView(
            style: const ElStyle(alignment: .centerRight, padding: EdgeInsets.symmetric(horizontal: 12)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ElText(_display, key: const ValueKey('calculator-result'), style: const TextStyle(fontSize: 36)),
            ),
          ),
        ),
        for (final row in ['C±⌫÷', '789×', '456−', '123+', '0.='])
          Expanded(
            child: Row(
              spacing: 2,
              children: [
                for (final key in row.split(''))
                  Expanded(
                    flex: key == '0' ? 2 : 1,
                    child: ElView(
                      key: ValueKey('calc-$key'),
                      event: ElEvent(onTap: (_) => setState(() => _press(key))),
                      style: ElStyle(
                        height: '100%',
                        alignment: .center,
                        fontSize: 18,
                        bgColor: key == '='
                            ? const Color(0xff9acff5)
                            : '0123456789.'.contains(key)
                            ? const Color(0xffffffff)
                            : _paper,
                        onHover: const ElStyle(bgColor: Color(0xffd0e8fc)),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: key == '⌫'
                            ? const ElIcon.svg(
                                '<svg viewBox="0 0 24 24"><path d="M2 12l6-7h14v14H8zM11 9l6 6m0-6-6 6" fill="none" stroke="#202020" stroke-width="1.5"/></svg>',
                                size: 20,
                              )
                            : ElText(key),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}
