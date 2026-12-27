part of 'notepad.dart';

/// 菜单助记键和键盘操作共享命令表。正文已处理的按键不会再次执行。
extension _PadCommands on _PadState {
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !window.active || busy || editor.currentState?.isComposing == true) return .ignored;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (!keyboard.isControlPressed &&
        !keyboard.isMetaPressed &&
        key != LogicalKeyboardKey.f1 &&
        key != LogicalKeyboardKey.f3 &&
        key != LogicalKeyboardKey.f5) {
      return .ignored;
    }
    if (keyboard.isControlPressed && !keyboard.isAltPressed) {
      if (key == LogicalKeyboardKey.numpadAdd || key == LogicalKeyboardKey.equal) {
        _zoom(10);
        return .handled;
      }
      if (key == LogicalKeyboardKey.numpadSubtract) {
        _zoom(-10);
        return .handled;
      }
    }
    bool invoke(List<MenuItem> items) {
      for (final item in items) {
        if (item.disabled) continue;
        if (item.shortcut?.matches(event) == true) {
          item.onPressed?.call();
          return true;
        }
        if (item.children.isNotEmpty && invoke(item.children)) return true;
      }
      return false;
    }

    return invoke(_menus()) ? .handled : .ignored;
  }

  void _zoom(int increment) => update(() => zoom = increment == 0 ? 100 : (zoom + increment).clamp(10, 500));

  void _stamp() {
    final now = session.localNow;
    final time = ShellClock.time(now, hour24: session.prefs.hour24);
    final date = ShellClock.date(now, separator: session.prefs.dateSeparator);
    editor.currentState?.insertText('$time $date');
  }

  List<MenuItem> _menus() {
    final caps = menu.value;
    final selected = caps.selected;
    final canEdit = !preview;
    const divider = MenuItem.divider();
    MenuItem command(String label, VoidCallback callback, {Shortcut? key, bool enabled = true, bool checked = false}) =>
        MenuItem(title: label, shortcut: key, disabled: !enabled, selected: checked, onPressed: callback);
    return [
      MenuItem(
        title: '文件(F)',
        children: [
          command('新建(N)', () => _run(() => _switch(open: false)), key: const Shortcut(.keyN, primary: true)),
          command(
            '新窗口(W)',
            () => session.launch(.notepad, newWindow: true),
            key: const Shortcut(.keyN, primary: true, shift: true),
          ),
          command('打开(O)…', () => _run(() => _switch(open: true)), key: const Shortcut(.keyO, primary: true)),
          command(
            '保存(S)',
            () => _run(() async {
              await _save();
            }),
            key: Shortcut.save,
            enabled: canEdit,
          ),
          command(
            '另存为(A)…',
            () => _run(() async {
              await _save(asCopy: true);
            }),
            key: const Shortcut(.keyS, primary: true, shift: true),
          ),
          divider,
          command('退出(X)', window.close),
        ],
      ),
      MenuItem(
        title: '编辑(E)',
        children: [
          command('撤销(U)', () => editor.currentState?.undo(), enabled: caps.undo && canEdit, key: Shortcut.undo),
          command('重做(R)', () => editor.currentState?.redo(), enabled: caps.redo && canEdit, key: Shortcut.redo),
          divider,
          command('剪切(T)', () => editor.currentState?.cutSelection(), enabled: selected && canEdit, key: Shortcut.cut),
          command('复制(C)', () => editor.currentState?.copySelection(), enabled: selected, key: Shortcut.copy),
          command('粘贴(P)', () => editor.currentState?.pasteText(), enabled: canEdit, key: Shortcut.paste),
          command(
            '删除(L)',
            () => editor.currentState?.insertText(''),
            enabled: selected && canEdit,
            key: const Shortcut(.delete),
          ),
          divider,
          command('查找(F)…', () => _run(() => _find(false)), key: const Shortcut(.keyF, primary: true)),
          command('查找下一个(N)', () => _run(() => _again(false)), key: const Shortcut(.f3), enabled: !caps.empty),
          command(
            '查找上一个(V)',
            () => _run(() => _again(true)),
            key: const Shortcut(.f3, shift: true),
            enabled: !caps.empty,
          ),
          command('替换(H)…', () => _run(() => _find(true)), key: const Shortcut(.keyH, primary: true), enabled: canEdit),
          command('转到(G)…', () => _run(_goTo), key: const Shortcut(.keyG, primary: true)),
          divider,
          command('全选(A)', () => editor.currentState?.selectAll(), enabled: !caps.empty, key: Shortcut.selectAll),
          command('时间/日期(D)', _stamp, key: const Shortcut(.f5), enabled: canEdit),
        ],
      ),
      MenuItem(
        title: '格式(O)',
        children: [
          command('自动换行(W)', () => update(() => wordWrap = !wordWrap), checked: wordWrap),
          command('字体(F)…', () => _run(_font)),
        ],
      ),
      MenuItem(
        title: '查看(V)',
        children: [
          MenuItem(
            title: '缩放(Z)',
            children: [
              command('放大(I)', () => _zoom(10), enabled: zoom < 500, key: const Shortcut(.equal, primary: true)),
              command('缩小(O)', () => _zoom(-10), enabled: zoom > 10, key: const Shortcut(.minus, primary: true)),
              command('恢复默认缩放(D)', () => _zoom(0), key: const Shortcut(.digit0, primary: true)),
            ],
          ),
          command('状态栏(S)', () => update(() => status = !status), checked: status),
        ],
      ),
      MenuItem(
        title: '帮助(H)',
        children: [
          command('查看帮助(H)', () => session.launch(.edge, page: 'app:notepad'), key: const Shortcut(.f1)),
          divider,
          command('关于记事本(A)', () => _run(() => _alert('记事本\n\n在虚拟桌面中编辑纯文本文件。文件只保存在本次会话中，关闭整个示例后不会写入电脑。'))),
        ],
      ),
    ];
  }
}
