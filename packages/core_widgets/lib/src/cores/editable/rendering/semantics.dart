part of '../view.dart';

/// 辅助技术复用输入事务和导航规则，不直接修改模型或维护第二份选区。
extension _EditableSemantics on EditableState {
  String? get _semanticValue {
    if (_obscured) return obscuringCharacter! * _buffer.length;
    final limit = semanticValueLimit;
    return limit == null || _buffer.length <= limit ? _buffer.text : null;
  }

  Semantics _editorSemantics(String? value) {
    final editable = !disabled && !readOnly;
    final selectable = !disabled && _interactive;
    return Semantics(
      properties: SemanticsProperties(
        textField: true,
        enabled: !disabled,
        focused: _semanticFocused,
        multiline: !_buffer.singleLine,
        readOnly: disabled || readOnly,
        obscured: _obscured,

        value: value,
        maxValueLength: _buffer.maxLength,
        currentValueLength: _buffer.length,
        onTap: disabled ? null : (readOnly ? requestEditorFocus : () => _requestKeyboard(requireCaret: true)),
        onSetText: editable ? _semanticSetText : null,
        onSetSelection: selectable ? _semanticSetSelection : null,
        onMoveCursorForwardByCharacter: selectable ? _semanticForwardCharacter : null,
        onMoveCursorBackwardByCharacter: selectable ? _semanticBackwardCharacter : null,
        onMoveCursorForwardByWord: selectable ? _semanticForwardWord : null,
        onMoveCursorBackwardByWord: selectable ? _semanticBackwardWord : null,
      ),
    );
  }

  void _updateEditorSemantics() {
    if (!_active) return;
    if (_editorKey.currentContext?.findRenderObject() case final RenderDiv box when box.attached) {
      final previous = box.semantics?.properties;
      final value = _semanticValue;
      if (previous?.value != value ||
          previous?.focused != _semanticFocused ||
          previous?.maxValueLength != _buffer.maxLength ||
          previous?.currentValueLength != _buffer.length) {
        box.commitSemantics(_editorSemantics(value));
      }
    }
  }

  bool? get _semanticFocused => !disabled && _focusNode.canRequestFocus ? _focusNode.hasFocus : null;

  void _semanticSetText(String text) {
    if (!_canApplyAsyncEdit) return;
    _buffer.closeHistoryRun();
    _buffer.applyInput(0, _buffer.length, text, selection: TextSelection.collapsed(offset: text.length));
    _buffer.closeHistoryRun();
  }

  void _semanticSetSelection(TextSelection selection) {
    if (!_active || _disposed || disabled || !_interactive) return;
    setSelection(selection);
  }

  void _semanticMove(_Boundary boundary, bool forward, bool extend) {
    if (!_active || _disposed || disabled || !_interactive) return;
    _move(boundary, forward, extend: extend);
  }

  void _semanticForwardCharacter(bool extend) => _semanticMove(_character, true, extend);
  void _semanticBackwardCharacter(bool extend) => _semanticMove(_character, false, extend);
  void _semanticForwardWord(bool extend) => _semanticMove(_word, true, extend);
  void _semanticBackwardWord(bool extend) => _semanticMove(_word, false, extend);

  void _semanticScroll(ScrollHostPosition position, AxisDirection direction) {
    if (!_active || _disposed || disabled || !position.alive || !position.hasDimensions) return;
    final step = position.viewportDimension * .8;
    // 语义方向描述内容移动方向，与滚动偏移增长方向相反。
    final target = (position.pixels + (position.axisDirection == direction ? -step : step)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    unawaited(position.animateTo(target, duration: const .new(milliseconds: 200), curve: Curves.linear));
  }
}

/// 正文只贡献选区和行内控件；滚动、回收行与光标属于文本框内部布局。
class _EditableBodySemantics extends SingleChildRenderObjectWidget {
  const _EditableBodySemantics({required this.state, required super.child});

  final EditableState state;

  @override
  _RenderEditableBodySemantics createRenderObject(BuildContext context) => _RenderEditableBodySemantics(state);

  @override
  void updateRenderObject(BuildContext context, _RenderEditableBodySemantics renderObject) =>
      renderObject.markNeedsSemanticsUpdate();
}

class _RenderEditableBodySemantics extends RenderProxyBox {
  _RenderEditableBodySemantics(this.state);

  final EditableState state;
  Listenable? _offset;

  void _syncScroll() {
    final offset = state.scrollState?.offset2DListenable;
    if (identical(offset, _offset)) return;
    _offset?.removeListener(markNeedsSemanticsUpdate);
    _offset = offset?..addListener(markNeedsSemanticsUpdate);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    state._buffer.addListener(markNeedsSemanticsUpdate);
    _syncScroll();
  }

  @override
  void detach() {
    state._buffer.removeListener(markNeedsSemanticsUpdate);
    _offset?.removeListener(markNeedsSemanticsUpdate);
    _offset = null;
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // 不建立新边界，让选区与外层文本框名称、值和动作合并成同一个节点。
    if (!state.disabled && state._interactive) config.textSelection = state._buffer.selection;
    // 把正文滚动能力并到文本框，保留读屏滚动，同时去掉中间的无名滚动边界。
    final scroll = state.scrollState;
    if (scroll == null) return;
    final position = state._buffer.singleLine ? scroll.secondaryPosition : scroll.position;
    if (position != null && position.hasDimensions && position.maxScrollExtent > position.minScrollExtent) {
      config
        ..hasImplicitScrolling = true
        ..scrollPosition = position.pixels
        ..scrollExtentMin = position.minScrollExtent
        ..scrollExtentMax = position.maxScrollExtent;
    }
    if (!state.disabled) {
      _scrollActions(config, scroll.position);
      if (scroll.secondaryPosition case final horizontal?) _scrollActions(config, horizontal);
    }
  }

  void _scrollActions(SemanticsConfiguration config, ScrollHostPosition position) {
    if (!position.hasDimensions) return;
    void install(AxisDirection direction) {
      void scroll() => state._semanticScroll(position, direction);
      switch (direction) {
        case AxisDirection.up:
          config.onScrollUp = scroll;
        case AxisDirection.down:
          config.onScrollDown = scroll;
        case AxisDirection.left:
          config.onScrollLeft = scroll;
        case AxisDirection.right:
          config.onScrollRight = scroll;
      }
    }

    if (position.pixels < position.maxScrollExtent) install(flipAxisDirection(position.axisDirection));
    if (position.pixels > position.minScrollExtent) install(position.axisDirection);
  }

  @override
  void performLayout() {
    super.performLayout();
    // 首次挂载和切换换行模式时，子视口的轴与行程均要在子树构建、布局后读取。
    _syncScroll();
    markNeedsSemanticsUpdate();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final scope = state._scopeOrNull;
    if (scope == null || scope.config.inlineRules.isEmpty || !hasSize) return;
    final lines = scope.lines.entries.toList();
    lines.sort((a, b) => a.key.compareTo(b.key));
    for (final entry in lines) {
      final line = entry.value;
      if (!line.hasViewportOffset) continue;
      final rect = MatrixUtils.transformRect(line.getTransformTo(this), line.semanticBounds);
      if (rect.overlaps(Offset.zero & size)) line.visitChildrenForSemantics(visitor);
    }
  }
}
