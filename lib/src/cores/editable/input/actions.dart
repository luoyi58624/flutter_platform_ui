part of '../view.dart';

/// 编辑命令保留输入事务；菜单、工具条和关闭行为由公共宿主统一处理。
extension _Actions on ElEditableViewState {
  TextInputAction get _inputAction =>
      (inputConfiguration ?? defaultInputConfiguration)?.inputAction ??
      (_buffer.singleLine ? TextInputAction.done : TextInputAction.newline);

  void _performAction(TextInputAction action) {
    // 多行文本的换行已经由输入法作为文字插入。
    if (action == TextInputAction.newline && !_buffer.singleLine) return;
    _buffer.finishImeComposition();
    onAction(action);
    if (!mounted) return;
    didPerformAction(action);
    if (!mounted) return;
    switch (action) {
      case TextInputAction.done || TextInputAction.go || TextInputAction.search || TextInputAction.send:
        _focusNode.unfocus();
      case TextInputAction.next:
        _focusNode.nextFocus();
      case TextInputAction.previous:
        _focusNode.previousFocus();
      default:
        break;
    }
  }

  void _replaceSelection(String text) {
    final selection = _alignInlineSelection(_buffer.selection);
    _buffer.applyInput(selection.start, selection.end, text);
  }

  SelectionActions _selectionActions({required bool toolbar}) {
    final buffer = _buffer;
    final revision = buffer.docRevision;
    final selection = buffer.selection;
    final ranged = !selection.isCollapsed;
    final plain = !_obscured;
    final editable = !readOnly;
    final all = selection.start == 0 && selection.end == buffer.length;
    bool currentTarget() =>
        mounted && identical(_buffer, buffer) && buffer.docRevision == revision && buffer.selection == selection;
    return SelectionActions(
      copy: () => _copy(cut: false),
      cut: () => _copy(cut: true),
      paste: _paste,
      selectAll: () {
        if (_interactive) _buffer.selectAll();
      },
      canCopy: _interactive && ranged && plain,
      canCut: _interactive && ranged && plain && editable,
      canPaste: editable,
      canSelectAll: _interactive && buffer.length > 0 && !all,
      selectedText: () => currentTarget() && ranged && plain ? buffer.selectedText : null,
      replace: !ranged || !plain || !editable
          ? null
          : (value) {
              // 系统文本处理可能离开应用，返回后只能替换发起操作时的同一份范围。
              if (currentTarget() && !readOnly && !_obscured && _interactive) {
                buffer.closeHistoryRun();
                _replaceSelection(value);
                buffer.closeHistoryRun();
              }
            },
    );
  }

  void _copy({required bool cut}) {
    final selection = _buffer.selection;
    if (selection.isCollapsed || _obscured || !_interactive) return;
    Clipboard.setData(ClipboardData(text: _buffer.selectedText));
    if (cut && !readOnly) _replaceSelection('');
  }

  Future<void> _paste() async {
    if (!_canApplyAsyncEdit) return;
    final generation = _asyncEditGeneration;
    final buffer = _buffer;
    final revision = buffer.docRevision;
    final selection = buffer.selection;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null ||
        text.isEmpty ||
        !_canApplyAsyncEdit ||
        generation != _asyncEditGeneration ||
        !identical(_buffer, buffer) ||
        buffer.docRevision != revision ||
        buffer.selection != selection) {
      return;
    }
    buffer.closeHistoryRun();
    buffer.applyInput(selection.start, selection.end, text);
    buffer.closeHistoryRun();
  }
}
