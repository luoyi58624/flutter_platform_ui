import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/session.dart';
import 'calculations.dart';

/// 窄窗以抽屉显示记录；窗口足够宽时直接停靠在右侧。按键和模式切换共享同一计算状态。
class const CalculatorApp({super.key, required final AppInstance instance}) extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) => WindowContent(
    titleBar: const WinTitleBarStyle(buttonWidth: 40, background: _Surface()),
    child: CalculatorApp(instance: instance),
  );
  @override
  State<CalculatorApp> createState() => _CalcState();
}

class _Surface extends StatelessWidget {
  const _Surface();
  @override
  Widget build(BuildContext context) =>
      Div(style: .new(bgColor: .new(DesktopSession.of(context).prefs.dark ? 0xff202020 : 0xfff3f3f3)));
}

class _CalcState extends State<CalculatorApp> {
  final model = DeskCalculator();
  final focus = FocusNode(debugLabel: '计算器');
  bool second = false, mem = false, show = false;
  WinWindow get window => widget.instance.window;
  late DesktopSession session;
  bool get science => model.scientific;
  Color get paper => Color(session.prefs.dark ? 0xff202020 : 0xfff3f3f3);
  Color get ink => session.prefs.foreground;
  Color get muted => Color(session.prefs.dark ? 0xffc3c3c3 : 0xff666666);
  Color get divider => Color(session.prefs.dark ? 0xff383838 : 0xffe3e3e3);

  @override
  void initState() {
    super.initState();
    widget.instance.route.addListener(_route);
    _route();
  }

  void _route() {
    final page = widget.instance.route.value;
    if (page == null) return;
    widget.instance.route.value = null;
    if (page == 'scientific' || page == 'standard') _mode(page == 'scientific');
  }

  @override
  void dispose() {
    widget.instance.route.removeListener(_route);
    model.dispose();
    focus.dispose();
    super.dispose();
  }

  void _mode(bool value) {
    setState(() {
      second = false;
      show = false;
      model.switchMode(value);
    });
    focus.requestFocus();
  }

  void _panel(bool memory, {bool visible = true}) {
    setState(() {
      mem = memory;
      show = visible;
    });
    focus.requestFocus();
  }

  void _tap(String key, {int index = 0}) {
    if (key == '2nd') {
      setState(() => second = !second);
    } else {
      model.press(key, index: index);
      if (key == 'MR' && show) _panel(mem, visible: false);
    }
    focus.requestFocus();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: model.display));
    } on PlatformException {
      if (mounted) session.notice('计算器', '无法写入剪贴板。', source: .calculator);
    }
  }

  Future<void> _paste() async {
    String? raw;
    try {
      raw = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      raw = null;
    }
    if (!mounted || !window.active || window.closed) return;
    if (raw == null || !model.paste(raw)) session.notice('计算器', '请粘贴单个有效数字。', source: .calculator);
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (!window.active || event is KeyUpEvent) return .ignored;
    if (Shortcut.copy.matches(event)) {
      _copy();
      return .handled;
    }
    if (Shortcut.paste.matches(event)) {
      _paste();
      return .handled;
    }
    if (const Shortcut(.digit1, alt: true).matches(event)) {
      _mode(false);
      return .handled;
    }
    if (const Shortcut(.digit2, alt: true).matches(event)) {
      _mode(true);
      return .handled;
    }
    if (const Shortcut(.keyH, control: true).matches(event)) {
      _panel(false);
      return .handled;
    }
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed) return .ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape && show) {
      _panel(mem, visible: false);
      return .handled;
    }
    final c = event.character;
    final key = switch (event.logicalKey) {
      LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter => '=',
      LogicalKeyboardKey.escape => 'C',
      LogicalKeyboardKey.delete => 'CE',
      LogicalKeyboardKey.backspace => '⌫',
      LogicalKeyboardKey.f9 => '±',
      LogicalKeyboardKey.numpadAdd => '+',
      LogicalKeyboardKey.digit8 when keys.isShiftPressed => '×',
      LogicalKeyboardKey.digit5 when keys.isShiftPressed => '%',
      LogicalKeyboardKey.digit6 when keys.isShiftPressed && science => 'xʸ',
      LogicalKeyboardKey.digit9 when keys.isShiftPressed && science => '(',
      LogicalKeyboardKey.digit0 when keys.isShiftPressed && science => ')',
      LogicalKeyboardKey.numpadDivide => '÷',
      LogicalKeyboardKey.numpadSubtract => '−',
      LogicalKeyboardKey.numpadMultiply => '×',
      LogicalKeyboardKey.period || LogicalKeyboardKey.numpadDecimal => '.',
      LogicalKeyboardKey.minus => '−',
      LogicalKeyboardKey.equal => keys.isShiftPressed ? '+' : '=',
      LogicalKeyboardKey.slash => '÷',
      _ => switch (c) {
        '*' => '×',
        '/' => '÷',
        '-' => '−',
        '+' || '=' || '%' => c,
        '^' when science => 'xʸ',
        '(' || ')' when science => c,
        _ => _digit(event.logicalKey, c),
      },
    };
    if (key == null) return .ignored;
    _tap(key);
    return .handled;
  }

  static const _numbers = [
    LogicalKeyboardKey.digit0,
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
    LogicalKeyboardKey.numpad0,
    LogicalKeyboardKey.numpad1,
    LogicalKeyboardKey.numpad2,
    LogicalKeyboardKey.numpad3,
    LogicalKeyboardKey.numpad4,
    LogicalKeyboardKey.numpad5,
    LogicalKeyboardKey.numpad6,
    LogicalKeyboardKey.numpad7,
    LogicalKeyboardKey.numpad8,
    LogicalKeyboardKey.numpad9,
  ];
  String? _digit(LogicalKeyboardKey key, String? ch) {
    if (ch != null && ch.length == 1 && int.tryParse(ch) != null) return ch;
    final at = _numbers.indexOf(key);
    return at < 0 ? null : '${at % 10}';
  }

  Widget _text(String text, {double size = 14, FontWeight? weight, Color? color}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: .new(fontSize: size, fontWeight: weight, color: color ?? ink, maxLines: 1),
    ),
  );

  Widget _header(bool docked) => SizedBox(
    height: 40,
    child: Row(
      children: [
        WinMenuButton(
          key: const ValueKey('calc-modes'),
          width: 44,
          height: 36,
          tooltip: '打开导航',
          items: [
            MenuItem(
              title: '标准',
              shortcut: const Shortcut(.digit1, alt: true),
              selected: !science,
              leading: const WinIcon(.calculator),
              onPressed: () => _mode(false),
            ),
            MenuItem(
              title: '科学',
              shortcut: const Shortcut(.digit2, alt: true),
              selected: science,
              leading: const WinIcon(.graph),
              onPressed: () => _mode(true),
            ),
            const MenuItem.divider(),
            MenuItem(title: '历史记录', onPressed: () => _panel(false)),
            MenuItem(title: '记忆', onPressed: () => _panel(true)),
            MenuItem(
              title: '获取帮助',
              onPressed: () => session.launch(.edge, page: 'app:calculator'),
            ),
          ],
          child: const WinIcon(.menu, size: 16),
        ),
        const SizedBox(width: 4),
        _text(science ? '科学' : '标准', size: 20, weight: FontWeight.w600),
        if (!science)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: WinCommandButton(
              width: 34,
              height: 32,
              tooltip: window.alwaysOnTop ? '取消置顶' : '置于顶层',
              onPressed: () => window.alwaysOnTop = !window.alwaysOnTop,
              selected: window.alwaysOnTop,
              child: WinIcon(window.alwaysOnTop ? .unpin : .pin, size: 15),
            ),
          ),
        const Spacer(),
        if (!docked)
          WinCommandButton(
            key: const ValueKey('calc-history'),
            width: 44,
            height: 36,
            tooltip: '历史记录',
            onPressed: () => _panel(false),
            child: const WinIcon(.recent, size: 18),
          ),
      ],
    ),
  );

  Widget _screen(double height) => WinContextMenu(
    getItems: () => [
      MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: _copy),
      MenuItem(title: '粘贴', shortcut: Shortcut.paste, onPressed: _paste),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (height > 55)
            Text(
              model.expression,
              style: .new(
                color: muted,
                fontSize: 14,
                lineHeight: 1.25,
                maxLines: 1,
                textOverflow: .ellipsis,
                textAlign: .right,
              ),
            ),
          Flexible(
            child: Div(
              style: .new(alignment: .centerRight, heightFactor: 1.25, width: '100%'),
              child: Div(
                semantics: .new(properties: SemanticsProperties(liveRegion: true)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    DeskCalculator.grouped(model.display),
                    key: const ValueKey('calc-output'),
                    style: .new(
                      fontSize: model.error != null ? 28 : 46,
                      lineHeight: 1.2,
                      fontWeight: .w600,
                      color: ink,
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _command(String label, VoidCallback? action, {double? width, bool selected = false}) => WinCommandButton(
    key: ValueKey('calc-command-$label'),
    height: 34,
    width: width,
    onPressed: action,
    selected: selected,
    style: const Style(padding: EdgeInsets.symmetric(horizontal: 3)),
    child: _text(label, size: 12),
  );

  Widget _memory(bool docked) => SizedBox(
    height: 36,
    child: Row(
      children: [
        for (final key in ['MC', 'MR', 'M+', 'M−', 'MS'])
          Expanded(child: _command(key, (key == 'MC' || key == 'MR') && model.memory.isEmpty ? null : () => _tap(key))),
        if (!docked) Expanded(child: _command('M⌄', model.memory.isEmpty ? null : () => _panel(true))),
        if (docked) const Spacer(),
      ],
    ),
  );

  Widget _functionBar() => Div(
    style: .new(
      height: 40,
      options: WinComponents.nativeLines,
      border: .only(borderTop: .new(borderColor: divider)),
    ),
    child: Row(
      children: [
        for (final name in ['三角学', '函数'])
          Flexible(
            child: WinMenuButton(
              key: ValueKey('calc-$name'),
              width: 102,
              height: 36,
              chevron: true,
              items: [
                for (final key
                    in name == '三角学'
                        ? ['sin', 'cos', 'tan', 'sin⁻¹', 'cos⁻¹', 'tan⁻¹']
                        : ['|x|', 'floor', 'ceil', 'round', '1/x', 'n!'])
                  MenuItem(title: key, onPressed: () => _tap(key)),
              ],
              child: _text(name == '三角学' ? '◿  三角学' : 'ƒ  函数', size: 13),
            ),
          ),
      ],
    ),
  );

  Widget? _keysCache;
  Object? _keySkin;

  /// 连续输入只刷新读数，数字变化不应使 35 个有独立焦点和指针状态的按键重新构建。
  Widget _pad() {
    final signature = (science, second, science && model.typing, ink, session.prefs.accent);
    if (_keySkin == signature && _keysCache != null) return _keysCache!;
    _keySkin = signature;
    final keys = science
        ? [
            '2nd',
            'π',
            'e',
            model.typing ? 'CE' : 'C',
            '⌫',
            second ? 'x³' : 'x²',
            '1/x',
            '|x|',
            'exp',
            'mod',
            second ? '∛x' : '√x',
            '(',
            ')',
            'n!',
            '÷',
            second ? 'ʸ√x' : 'xʸ',
            '7',
            '8',
            '9',
            '×',
            second ? '2ˣ' : '10ˣ',
            '4',
            '5',
            '6',
            '−',
            second ? 'logᵧ' : 'log',
            '1',
            '2',
            '3',
            '+',
            second ? 'eˣ' : 'ln',
            '±',
            '0',
            '.',
            '=',
          ]
        : [
            '%',
            'CE',
            'C',
            '⌫',
            '1/x',
            'x²',
            '√x',
            '÷',
            '7',
            '8',
            '9',
            '×',
            '4',
            '5',
            '6',
            '−',
            '1',
            '2',
            '3',
            '+',
            '±',
            '0',
            '.',
            '=',
          ];
    Widget keycap(String key) {
      final accent = key == '=' || key == '2nd' && second;
      final normal = int.tryParse(key) != null || key == '.' || key == '±';
      final tone = accent
          ? WinKeyTone.accent
          : normal
          ? WinKeyTone.normal
          : WinKeyTone.function;
      final big = const {'÷', '×', '−', '+', '='}.contains(key);
      final label = switch (key) {
        '÷' => '除以',
        '×' => '乘以',
        '−' => '减',
        '+' => '加',
        '=' => '等于',
        '⌫' => '退格',
        '±' => '切换正负',
        '.' => '小数点',
        'CE' => '清除输入',
        'C' => '清除',
        '2nd' => '第二功能',
        'x²' => '平方',
        '√x' => '平方根',
        '1/x' => '倒数',
        _ => key,
      };
      return WinKeycap(
        key: ValueKey('calc-$key'),
        semanticLabel: label,
        onPressed: () => _tap(key),
        tone: tone,
        repeat: key == '⌫',
        style: const Style(minHeight: 0, minWidth: 0, padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1)),
        child: key == '⌫'
            ? WinIcon(.backspace, size: 15, color: ink)
            : _text(
                key == '2nd' ? '2ⁿᵈ' : key,
                size: big
                    ? 21
                    : normal
                    ? 17
                    : 14,
                weight: normal ? FontWeight.w500 : FontWeight.normal,
                color: accent
                    ? (session.prefs.accent.computeLuminance() > .35
                          ? const Color(0xff101010)
                          : const Color(0xffffffff))
                    : ink,
              ),
      );
    }

    return _keysCache = Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: WinUniformGrid(columns: science ? 5 : 4, spacing: 3, children: [for (final key in keys) keycap(key)]),
    );
  }

  Widget _math(bool docked) => LayoutBuilder(
    builder: (context, box) {
      final height = box.maxHeight;
      final showMemory = height >= 340;
      final functions = science && height >= 390;
      final toggle = science && height >= 445;
      final gap = toggle ? ((height - 520) * .13).clamp(0.0, 14.0) : 0.0;
      final available =
          height -
          (height >= 182 ? 40 : 0) -
          (showMemory ? 36 : 0) -
          (functions ? 40 : 0) -
          (toggle ? 36 : 0) -
          gap * 2;
      final output = math.min(available * .27, math.min(152.0, math.max(34.0, available - (science ? 7 : 6) * 38)));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (height >= 182) _header(docked),
          SizedBox(height: output, child: _screen(output)),
          if (gap > 0) SizedBox(height: gap),
          if (toggle)
            SizedBox(
              height: 36,
              child: Row(
                children: [
                  _command(model.angle, () => _tap(model.angle), width: 80),
                  _command('F-E', () => _tap('F-E'), width: 80, selected: model.exponential),
                ],
              ),
            ),
          if (showMemory) _memory(docked),
          if (gap > 0) SizedBox(height: gap),
          if (functions) _functionBar(),
          Expanded(child: _pad()),
        ],
      );
    },
  );

  Widget _panelTitle(bool memory) {
    final current = mem == memory;
    return WinCommandButton(
      key: ValueKey(memory ? 'calc-memory-tab' : 'calc-history-tab'),
      height: 40,
      style: const Style(padding: EdgeInsets.symmetric(horizontal: 10)),
      onPressed: () => _panel(memory),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(height: 40, child: _text(memory ? '记忆' : '历史记录', size: 14, weight: FontWeight.w500)),
          if (current)
            Positioned(
              bottom: 0,
              child: Div(
                style: .new(bgColor: session.prefs.accent),
                child: const SizedBox(width: 18, height: 2),
              ),
            ),
        ],
      ),
    );
  }

  Widget _entry(int i) {
    final note = mem ? null : model.history[i];
    final number = note?.answer ?? model.memory[i];
    final value = DeskCalculator.grouped(DeskCalculator.format(number));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        WinCommandButton(
          key: ValueKey('calc-row-$i'),
          style: const Style(padding: EdgeInsets.zero),
          semanticLabel: mem ? '召回 $value' : '${note!.expression} $value',
          onPressed: () {
            if (note == null) {
              _tap('MR', index: i);
            } else {
              model.recall(note);
              _panel(false, visible: false);
            }
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (note != null) ...[
                  Div(
                    style: .new(alignment: .centerRight, width: '100%'),
                    child: _text(note.expression, size: 14, color: muted),
                  ),
                  const SizedBox(height: 5),
                ],
                Div(
                  style: .new(alignment: .centerRight, width: '100%'),
                  child: _text(value, size: 25, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        if (mem)
          Padding(
            padding: const EdgeInsets.only(right: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final op in ['remove', 'M+', 'M−'])
                  WinCommandButton(
                    key: ValueKey('calc-memory-$op-$i'),
                    width: 44,
                    height: 30,
                    onPressed: () => _tap(op, index: i),
                    child: _text(op == 'remove' ? 'MC' : op, size: 12),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _records(bool docked) {
    final count = mem ? model.memory.length : model.history.length;
    return Div(
      style: .new(bgColor: paper),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _panelTitle(false),
              _panelTitle(true),
              const Spacer(),
              if (!docked)
                WinCommandButton(
                  key: const ValueKey('calc-dismiss'),
                  height: 40,
                  width: 40,
                  tooltip: '关闭记录',
                  onPressed: () => _panel(mem, visible: false),
                  child: const WinIcon(.down, size: 13),
                ),
            ],
          ),
          Expanded(
            child: count == 0
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(10, 21, 10, 0),
                    child: Text(
                      mem ? '内存中没有保存任何内容。' : '尚无历史记录。',
                      style: .new(fontSize: 14, color: ink, maxLines: 3, textOverflow: .ellipsis),
                    ),
                  )
                : Scroll.virtual(
                    key: ValueKey(mem),
                    primary: false,
                    segments: [VirtualList.builder(itemCount: count, itemBuilder: (context, i) => _entry(i))],
                  ),
          ),
          if (count > 0)
            Div(
              style: .new(alignment: .centerRight, width: '100%'),
              child: WinCommandButton(
                key: const ValueKey('calc-clear-records'),
                width: 46,
                height: 40,
                tooltip: mem ? '清除记忆' : '清除历史记录',
                onPressed: mem ? () => _tap('MC') : model.clearHistory,
                child: const WinIcon(.trash, size: 16),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    WinWindow.of(context);
    return WinFluent(
      child: Focus(
        autofocus: true,
        focusNode: focus,
        onKeyEvent: _keys,
        child: Div(
          style: .new(bgColor: paper),
          child: LayoutBuilder(
            builder: (context, box) {
              final docked = box.maxWidth >= 650;
              return ListenableBuilder(
                listenable: model,
                builder: (context, _) {
                  if (docked) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _math(true)),
                        SizedBox(width: 320, child: _records(true)),
                      ],
                    );
                  }
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ExcludeFocus(excluding: show, child: _math(false)),
                      if (show) ...[
                        Div(
                          event: .new(behavior: .opaque, onTap: (_) => _panel(mem, visible: false)),
                          child: const Div(style: .new(bgColor: .new(0x40000000))),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: math.max(99, box.maxHeight * .78),
                          child: Div(
                            style: .new(
                              boxShadow: const [
                                BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, -3)),
                              ],
                            ),
                            child: _records(false),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
