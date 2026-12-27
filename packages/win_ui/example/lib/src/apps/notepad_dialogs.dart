part of 'notepad.dart';

extension _PadDialogs on _PadState {
  /// 重复查找和行号校验都不应因按下 Enter 丢失输入焦点，组字确认仍由 IME 处理。
  KeyEventResult _enter(KeyEvent event, GlobalKey<InputState> key, VoidCallback action) {
    if (event is! KeyDownEvent ||
        key.currentState?.isComposing == true ||
        (event.logicalKey != LogicalKeyboardKey.enter && event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
      return .ignored;
    }
    action();
    return .handled;
  }

  bool _seek({bool? backwards}) {
    final field = editor.currentState;
    if (field == null) return false;
    final selection = search.next(field.text, field.selection, backwards: backwards);
    if (selection == null) return false;
    field.setSelection(selection);
    field.revealCaret();
    return true;
  }

  Future<void> _again(bool backwards) async {
    if (search.term.isEmpty) return _find(false);
    if (!_seek(backwards: backwards)) await _alert('找不到“${search.term}”。');
  }

  /// 查找窗口可连续定位、替换。搜索状态由当前文档窗口保留，替换全部只占一步撤销。
  Future<void> _find(bool replace) async {
    final field = editor.currentState!;
    final selected = field.selection.textInside(field.text);
    if (selected.isNotEmpty && !selected.contains('\n')) search.term = selected;
    final input = GlobalKey<InputState>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      input.currentState?.selectAll();
    });
    String message = '';
    await WinDialog.show<void>(
      context,
      width: 485,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          void seek() {
            if (search.term.isEmpty) return;
            final found = _seek();
            refresh(
              () => message = found ? '第 ${location.value.$1} 行，第 ${location.value.$2} 列' : '找不到“${search.term}”。',
            );
          }

          void one() {
            if (!alive || search.term.isEmpty) return;
            if (search.selected(field.text, field.selection)) {
              field.closeHistoryRun();
              field.insertText(search.replacement);
              field.closeHistoryRun();
            }
            seek();
          }

          void all() {
            if (!alive || search.term.isEmpty) return;
            final (next, count) = search.replaceAll(field.text);
            if (next != field.text) {
              field.closeHistoryRun();
              field.replaceRange(0, field.text.length, next);
              field.closeHistoryRun();
            }
            refresh(() => message = count == 0 ? '找不到“${search.term}”。' : '已替换 $count 处。');
          }

          final compact = MediaQuery.sizeOf(ctx).width < 440 || MediaQuery.textScalerOf(ctx).scale(12) > 15;
          Widget row(String title, Widget child) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(width: compact ? 76 : 96, child: Text(title)),
                Expanded(child: child),
              ],
            ),
          );
          return WinDialog(
            title: replace ? '替换' : '查找',
            padding: compact ? const EdgeInsets.fromLTRB(12, 10, 12, 12) : const EdgeInsets.fromLTRB(22, 16, 22, 22),
            actions: [
              WinButton(
                key: const ValueKey('note-next'),
                disabled: search.term.isEmpty,
                primary: true,
                onTap: (_) => seek(),
                child: compact ? '下一个' : '查找下一个(F)',
              ),
              if (replace) ...[
                WinButton(
                  key: const ValueKey('note-one'),
                  disabled: search.term.isEmpty,
                  onTap: (_) => one(),
                  child: compact ? '替换' : '替换(R)',
                ),
                WinButton(
                  key: const ValueKey('note-all'),
                  disabled: search.term.isEmpty,
                  onTap: (_) => all(),
                  child: compact ? '全部替换' : '全部替换(A)',
                ),
              ],
              WinButton(onTap: (_) => Navigator.pop(ctx), child: '取消'),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row(
                  compact ? '查找:' : '查找内容(N):',
                  WinInput(
                    key: input,
                    autofocus: true,
                    value: search.term,
                    onKeyEvent: (_, event) => _enter(event, input, seek),
                    onChanged: (v) => refresh(() {
                      search.term = v;
                      message = '';
                    }),
                    onSubmitted: (_) => seek(),
                  ),
                ),
                if (replace)
                  row(
                    compact ? '替换:' : '替换为(P):',
                    WinInput(
                      key: const ValueKey('note-replacement'),
                      value: search.replacement,
                      onChanged: (v) => search.replacement = v,
                      onSubmitted: (_) => one(),
                    ),
                  ),
                Wrap(
                  spacing: 16,
                  runSpacing: 9,
                  children: [
                    WinCheckbox(
                      value: search.matchCase,
                      label: '区分大小写(C)',
                      onChanged: (v) => refresh(() => search.matchCase = v),
                    ),
                    WinCheckbox(value: search.wrap, label: '循环搜索(R)', onChanged: (v) => refresh(() => search.wrap = v)),
                    WinCheckbox(
                      value: search.reverse,
                      label: '向上(U)',
                      onChanged: (v) => refresh(() => search.reverse = v),
                    ),
                  ],
                ),
                if (message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Div(
                      semantics: .new(properties: SemanticsProperties(liveRegion: true)),
                      child: Text(message, style: .new(maxLines: 3, textOverflow: .ellipsis)),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _goTo() async {
    final count = source.index(content);
    final key = GlobalKey<InputState>();
    WidgetsBinding.instance.addPostFrameCallback((_) => key.currentState?.selectAll());
    var value = '${location.value.$1}';
    bool error = false;
    final line = await WinDialog.show<int>(
      context,
      width: 315,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          void submit() {
            final number = int.tryParse(value);
            if (number == null || number < 1 || number > count) {
              refresh(() => error = true);
              key.currentState?.selectAll();
              return;
            }
            Navigator.pop(ctx, number);
          }

          return WinDialog(
            title: '转到指定行',
            actions: [
              WinButton(primary: true, onTap: (_) => submit(), child: '转到(G)'),
              WinButton(onTap: (_) => Navigator.pop(ctx), child: '取消'),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('行号(L):'),
                const SizedBox(height: 5),
                WinInput(
                  key: key,
                  autofocus: true,
                  value: value,
                  error: error,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onKeyEvent: (_, event) => _enter(event, key, submit),
                  onChanged: (v) => value = v,
                  onSubmitted: (_) => submit(),
                ),
                if (error) Padding(padding: const EdgeInsets.only(top: 6), child: Text('请输入 1 到 $count 之间的行号。')),
              ],
            ),
          );
        },
      ),
    );
    if (line == null || !alive) return;
    final field = editor.currentState!;
    field.setSelection(TextSelection.collapsed(offset: source.lineStart(field.text, line)));
    field.revealCaret();
  }

  Future<void> _font() async {
    final fonts = ['Consolas', 'Cascadia Mono', 'Courier New', 'Microsoft YaHei', 'SimSun', 'Segoe UI'];
    final names = ['常规', '斜体', '粗体', '粗斜体'];
    String face = family;
    int weight = (bold ? 2 : 0) + (italic ? 1 : 0);
    double size = fontSize;
    final ok = await WinDialog.show<bool>(
      context,
      width: 540,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          Widget option(String label, double width, Widget child) => SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [Text(label), const SizedBox(height: 6), child],
            ),
          );
          return WinDialog(
            title: '字体',
            actions: [
              WinButton(primary: true, onTap: (_) => Navigator.pop(ctx, true), child: '确定'),
              WinButton(onTap: (_) => Navigator.pop(ctx), child: '取消'),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    option(
                      '字体(F):',
                      204,
                      WinComboBox<String>(
                        value: face,
                        options: [for (final f in fonts) SelectOption(value: f)],
                        onChanged: (v) => refresh(() => face = v ?? face),
                      ),
                    ),
                    option(
                      '字形(Y):',
                      128,
                      WinComboBox<int>(
                        value: weight,
                        options: [for (final (i, n) in names.indexed) SelectOption(value: i, label: n)],
                        onChanged: (v) => refresh(() => weight = v ?? weight),
                      ),
                    ),
                    option(
                      '大小(S):',
                      88,
                      WinNumberBox(
                        value: size,
                        min: 8,
                        max: 72,
                        precision: 0,
                        onChanged: (n) {
                          if (n != null && n >= 8 && n <= 72) refresh(() => size = n.toDouble());
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text('示例'),
                Div(
                  style: .new(
                    alignment: .center,
                    height: 124,
                    margin: const .only(top: 6),
                    border: .all(borderColor: const .new(0xffa6a6a6)),
                  ),
                  child: Text(
                    'AaBbYyZz 中文',
                    style: .new(
                      fontFamily: face,
                      fontWeight: weight >= 2 ? FontWeight.bold : FontWeight.normal,
                      fontStyle: weight.isOdd ? FontStyle.italic : FontStyle.normal,
                      fontSize: size,
                      maxLines: 1,
                      textOverflow: .clip,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (ok == true) {
      update(() {
        family = face;
        fontSize = size;
        italic = weight.isOdd;
        bold = weight >= 2;
      });
    }
  }
}
