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

  Future<void> _again(bool backwards) async {
    if (search.term.isEmpty) return _find(false);
    final field = editor.currentState;
    if (field != null && !search.seek(field, backwards: backwards)) await _alert('找不到“${search.term}”。');
  }

  /// 每个文档持有自己的查找参数，查找窗口复用正文的选区和撤销记录。
  Future<void> _find(bool replace) => WinFindReplaceDialog.show(
    context,
    editor: editor.currentState!,
    search: search,
    replace: replace,
    showWrap: true,
    describe: (_) => '第 ${location.value.$1} 行，第 ${location.value.$2} 列',
  );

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
    final result = await WinFontDialog.show(
      context,
      initial: font,
      fontFamilies: const [...WinFontDialog.families, 'Cascadia Mono'],
    );
    if (result != null && alive) update(() => font = result);
  }
}
