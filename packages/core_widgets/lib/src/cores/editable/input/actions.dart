part of '../view.dart';

/// 编辑命令保留输入事务；菜单、工具条和关闭行为由公共宿主统一处理。
extension _Actions on EditableState {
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
      copy: () => _clipboard(.copy),
      cut: () => _clipboard(.cut),
      paste: () => _clipboard(.paste),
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

  /// 菜单与快捷键共用一次平台事务。写入成功才删除原文；连续发起时只接受最新命令。
  Future<void> _clipboard(ContextMenuButtonType command) async {
    if (!mounted || !_active || _routePopped || disabled || readOnly && command != .copy) return;
    if (command != .paste && (_buffer.selection.isCollapsed || _obscured || !_interactive)) return;
    final generation = ++_asyncEditGeneration;
    final String text;
    try {
      switch (command) {
        case .paste:
          final value = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
          if (value == null || value.isEmpty) return;
          text = value;
        case .cut || .copy:
          await Clipboard.setData(ClipboardData(text: _buffer.selectedText));
          if (command == .copy) return;
          text = '';
        default:
          return;
      }
    } on PlatformException {
      // 剪贴板可能被占用或权限被拒绝，不能提交半次操作。
      return;
    } on MissingPluginException {
      return;
    }
    if (generation != _asyncEditGeneration || !_canApplyAsyncEdit) return;
    if (command == .cut && (_obscured || !_interactive)) return;
    _buffer.closeHistoryRun();
    _replaceSelection(text);
    _buffer.closeHistoryRun();
  }
}
