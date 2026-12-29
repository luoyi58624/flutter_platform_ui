part of '../view.dart';

typedef _Boundary = TextPosition Function(TextPosition position, bool forward);

/// 键盘交互：标准命令复用 [Shortcut]，编辑器自行处理光标导航、连续删除和输入法。
///
/// 修饰键按平台取：苹果系用 Command 作命令键、Option 按词、Command 加方向到行首尾和文首尾；
/// 其他平台用 Ctrl 作命令键并按词，Home 和 End 到行首尾。
extension _Keyboard on EditableState {
  // 按键由焦点宿主的 Event 送达，不依赖焦点树的父子关系：外部传入的焦点节点可能挂在别处。
  // 只有真正消费的按键才阻止默认动作并停止冒泡，外层文档选区不会再响应同一次全选或复制。
  void _handleKey(KeyEventDetails e) {
    // 焦点在清除、密码等附属按钮上时，外框仍保持编辑态，但不能抢走按钮的回车或删除正文。
    if (!_focusNode.hasPrimaryFocus) return;
    switch (_dispatchKey(e.originalEvent)) {
      case .ignored:
        return;
      case .skipRemainingHandlers:
        e.deferToPlatform();
      case .handled:
        e
          ..preventDefault()
          ..stopPropagation();
    }
  }

  // 依次交给调用方回调、回车处理和按键表。
  KeyEventResult _dispatchKey(KeyEvent event) {
    final custom = onKeyEvent(_focusNode, event);
    if (custom != KeyEventResult.ignored) return custom;
    if (!_focused) return .ignored;
    final key = event.logicalKey;
    // ignored 会继续触发 WidgetsApp 的焦点遍历，handled 又会吃掉候选键。
    // 导航、翻页、确认和取消留给平台；其余键仍沿用原来的快捷键与 Tab 行为。
    if (_buffer.hasActiveImeComposition) {
      return switch (key) {
        LogicalKeyboardKey.arrowUp ||
        LogicalKeyboardKey.arrowDown ||
        LogicalKeyboardKey.arrowLeft ||
        LogicalKeyboardKey.arrowRight ||
        LogicalKeyboardKey.home ||
        LogicalKeyboardKey.end ||
        LogicalKeyboardKey.pageUp ||
        LogicalKeyboardKey.pageDown ||
        LogicalKeyboardKey.enter ||
        LogicalKeyboardKey.numpadEnter ||
        LogicalKeyboardKey.space ||
        LogicalKeyboardKey.escape => .skipRemainingHandlers,
        _ => .ignored,
      };
    }
    if (event is KeyUpEvent) return .ignored;
    final keyboard = HardwareKeyboard.instance;
    final enter = key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter;
    if (enter && !keyboard.isControlPressed && !keyboard.isMetaPressed && !keyboard.isAltPressed) {
      // 硬件回车在这里消费，引擎就不会再经输入通道重复插入换行或动作。
      if (_buffer.singleLine) {
        if (event is KeyDownEvent) _performAction(_inputAction);
      } else {
        _replaceSelection('\n');
      }
      return KeyEventResult.handled;
    }
    return _runKey(event) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// 处理一次按下或重复的按键，返回是否已消费。
  bool _runKey(KeyEvent event) {
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final shift = keyboard.isShiftPressed;
    final ctrl = keyboard.isControlPressed, alt = keyboard.isAltPressed, meta = keyboard.isMetaPressed;
    final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    final plain = !ctrl && !alt && !meta;
    final command = apple ? meta && !ctrl && !alt : ctrl && !alt && !meta;
    final byWord = apple ? alt && !ctrl && !meta : command;
    final byLine = apple && command;
    switch (key) {
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
        final forward = key == LogicalKeyboardKey.arrowRight;
        if (plain) {
          _move(_character, forward, extend: shift, step: true);
        } else if (byWord) {
          _move(_word, forward, extend: shift);
        } else if (byLine) {
          _move(_visualLine, forward, extend: shift);
        } else {
          return false;
        }
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowDown:
        final forward = key == LogicalKeyboardKey.arrowDown;
        if (plain) {
          _moveVertical(forward, extend: shift, rows: 1);
        } else if (byLine) {
          _move(_document, forward, extend: shift);
        } else if (apple && byWord) {
          _move(_paragraph, forward, extend: shift);
        } else {
          return false;
        }
      case LogicalKeyboardKey.home || LogicalKeyboardKey.end:
        final forward = key == LogicalKeyboardKey.end;
        if (apple ? plain : command) {
          _move(_document, forward, extend: shift);
        } else if (plain) {
          _move(_visualLine, forward, extend: shift);
        } else {
          return false;
        }
      case LogicalKeyboardKey.pageUp || LogicalKeyboardKey.pageDown:
        if (!plain) return false;
        _moveVertical(key == LogicalKeyboardKey.pageDown, extend: shift, rows: _pageRows);
      case LogicalKeyboardKey.backspace || LogicalKeyboardKey.delete:
        final forward = key == LogicalKeyboardKey.delete;
        if (plain && shift && forward && !apple) {
          _clipboard(.cut);
        } else if (plain) {
          _delete(forward, _character);
        } else if (byWord) {
          _delete(forward, _word);
        } else if (byLine) {
          _delete(forward, _visualLine);
        } else {
          return false;
        }
      case LogicalKeyboardKey.insert when !apple && (command || plain && shift):
        _clipboard(shift ? .paste : .copy);
      default:
        return _runShortcut(event);
    }
    return true;
  }

  /// 按平台匹配标准命令。额外支持的粘贴、重做组合只在编辑器内有效，
  /// 不改变菜单展示的主快捷键，也不抢占外层的其他组合键。
  bool _runShortcut(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (Shortcut.selectAll.matches(event)) {
      if (_interactive) _buffer.selectAll();
    } else if (Shortcut.copy.matches(event)) {
      _clipboard(.copy);
    } else if (Shortcut.cut.matches(event)) {
      _clipboard(.cut);
    } else if (Shortcut.paste.matches(event) || const Shortcut(.keyV, primary: true, shift: true).matches(event)) {
      _clipboard(.paste);
    } else if (Shortcut.undo.matches(event)) {
      if (!readOnly) _buffer.undo();
    } else if (Shortcut.redo.matches(event) || _alternateRedo?.matches(event) == true) {
      if (!readOnly) _buffer.redo();
    } else {
      return false;
    }
    return true;
  }

  /// 非 Apple 编辑器在平台主组合之外，同时兼容 Ctrl+Y 和 Ctrl+Shift+Z。
  Shortcut? get _alternateRedo => switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => null,
    TargetPlatform.windows => const Shortcut(.keyZ, control: true, shift: true),
    _ => const Shortcut(.keyY, control: true),
  };

  /// macOS 把没被消费的 Ctrl 组合键换成标准 selector 经输入通道送回，这里接住常用的几个。
  void _runSelector(String name) {
    switch (name) {
      case 'moveForward:' || 'moveRight:':
        _move(_character, true, extend: false, step: true);
      case 'moveBackward:' || 'moveLeft:':
        _move(_character, false, extend: false, step: true);
      case 'moveDown:':
        _moveVertical(true, extend: false, rows: 1);
      case 'moveUp:':
        _moveVertical(false, extend: false, rows: 1);
      case 'moveToBeginningOfParagraph:':
        _move(_paragraph, false, extend: false);
      case 'moveToEndOfParagraph:':
        _move(_paragraph, true, extend: false);
      case 'deleteForward:':
        _delete(true, _character);
      case 'deleteBackward:':
        _delete(false, _character);
      case 'deleteToEndOfParagraph:':
        _delete(true, _paragraph);
    }
  }

  // --- 边界 -------------------------------------------------------------

  TextPosition _character(TextPosition position, bool forward) => _navigation.character(position, forward);

  TextPosition _word(TextPosition position, bool forward) => _navigation.word(position, forward);

  TextPosition _visualLine(TextPosition position, bool forward) => _navigation.visualLine(position, forward);

  TextPosition _paragraph(TextPosition position, bool forward) => _navigation.paragraph(position, forward);

  TextPosition _document(TextPosition position, bool forward) => _navigation.document(position, forward);

  TextPosition _verticalStep(TextPosition position, bool down, double x) => _navigation.vertical(position, down, x);

  // 翻页按内容区（视口高减上下内边距）放得下的行数，保留一行重叠。
  int get _pageRows {
    final layout = _editableLayout;
    final rowHeight = _scope.layoutOf(_buffer.lineAtOffset(_buffer.selection.extentOffset)).rowHeight;
    if (layout == null || rowHeight <= 0) return 1;
    final available = math.max(0.0, layout.viewportRect.height - _scope.contentPadding.value.vertical);
    return math.max(1, (available / rowHeight + 1e-4).floor() - 1);
  }

  // --- 动作 -------------------------------------------------------------

  void _select(TextSelection selection) {
    selection = _alignInlineSelection(selection);
    if (!_interactive && !selection.isCollapsed) selection = TextSelection.collapsed(offset: selection.extentOffset);
    _animateCaret(selection);
    _buffer.setSelection(selection);
  }

  void _move(_Boundary boundary, bool forward, {required bool extend, bool step = false}) {
    final selection = _buffer.selection;
    // 有选区时，不带 Shift 的左右键先收拢到选区的对应一端。
    if (step && !extend && !selection.isCollapsed) {
      return _select(TextSelection.collapsed(offset: forward ? selection.end : selection.start));
    }
    final target = boundary(selection.extent, forward);
    _select(
      extend
          ? TextSelection(baseOffset: selection.baseOffset, extentOffset: target.offset, affinity: target.affinity)
          : TextSelection.collapsed(offset: target.offset, affinity: target.affinity),
    );
  }

  void _moveVertical(bool forward, {required bool extend, required int rows}) {
    final selection = _buffer.selection;
    var position = selection.extent;
    final line = _buffer.lineAtOffset(position.offset);
    final layout = _scope.layoutOf(line);
    // 行盒可能因右对齐或居中而平移；相对于共同锚点保留列，不依赖最宽行是否还在窗口里。
    final x = _xGoal ??=
        layout.caretRect(position.offset - layout.start, position.affinity, 0).left -
        _scope.config.lineAnchor * layout.painter.width;
    for (var i = 0; i < rows; i++) {
      final next = _verticalStep(position, forward, x);
      if (next == position) break;
      position = next;
    }
    // 连续上下移动沿用同一个横坐标，经过短行后还能回到原来的列。
    _keepXGoal = true;
    _select(
      extend
          ? TextSelection(baseOffset: selection.baseOffset, extentOffset: position.offset, affinity: position.affinity)
          : TextSelection.collapsed(offset: position.offset, affinity: position.affinity),
    );
    _keepXGoal = false;
  }

  void _delete(bool forward, _Boundary boundary) {
    if (readOnly) return;
    final selection = _buffer.selection;
    if (!selection.isCollapsed) return _replaceSelection('');
    if (_scope.caretAfterTrailing) return;
    final target = boundary(selection.extent, forward).offset;
    final from = math.min(selection.extentOffset, target), to = math.max(selection.extentOffset, target);
    if (from == to) return;
    final range = _expandInlineRange(TextRange(start: from, end: to));
    _buffer.applyInput(range.start, range.end, '');
  }
}
