part of '../view.dart';

/// 辅助技术复用输入事务和导航规则，不直接修改模型或维护第二份选区。
extension _EditableSemantics on ElEditableViewState {
  String? get _semanticValue {
    if (_obscured) return obscuringCharacter! * _buffer.length;
    final limit = semanticValueLimit;
    return limit == null || _buffer.length <= limit ? _buffer.text : null;
  }

  ElSemantics _editorSemantics(String? value) {
    final editable = !disabled && !readOnly;
    final selectable = !disabled && _interactive;
    return ElSemantics(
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
    if (_editorKey.currentContext?.findRenderObject() case final ElRenderView box when box.attached) {
      final previous = box.semantics?.properties;
      final value = _semanticValue;
      if (previous?.value != value ||
          previous?.focused != _semanticFocused ||
          previous?.maxValueLength != _buffer.maxLength ||
          previous?.currentValueLength != _buffer.length) {
        box.semantics = _editorSemantics(value);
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

  void _semanticScroll(ScrollController controller, AxisDirection direction) {
    if (!_active || _disposed || disabled || !controller.hasClients) return;
    final position = controller.positions.last;
    if (!position.hasContentDimensions) return;
    final step = position.viewportDimension * .8;
    // 语义方向描述内容移动方向，与滚动偏移增长方向相反。
    final target = (position.pixels + (position.axisDirection == direction ? -step : step)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    unawaited(position.animateTo(target, duration: const Duration(milliseconds: 200), curve: Curves.linear));
  }
}

/// 正文只贡献选区和行内控件；滚动、回收行与光标属于文本框内部布局。
class _EditableBodySemantics extends SingleChildRenderObjectWidget {
  const _EditableBodySemantics({required this.state, required super.child});

  final ElEditableViewState state;

  @override
  _RenderEditableBodySemantics createRenderObject(BuildContext context) => _RenderEditableBodySemantics(state);

  @override
  void updateRenderObject(BuildContext context, _RenderEditableBodySemantics renderObject) => renderObject.sync();
}

class _RenderEditableBodySemantics extends RenderProxyBox {
  _RenderEditableBodySemantics(this.state) : _vertical = state._vertical {
    sync();
  }

  final ElEditableViewState state;
  ScrollController _vertical;
  ScrollController? _horizontal;

  void sync() {
    final vertical = state._vertical;
    if (!identical(vertical, _vertical)) {
      if (attached) _vertical.removeListener(sync);
      _vertical = vertical;
      if (attached) _vertical.addListener(sync);
    }
    final horizontal = state.softWrap ? null : state._horizontal;
    if (!identical(horizontal, _horizontal)) {
      if (attached) _horizontal?.removeListener(sync);
      _horizontal = horizontal;
      if (attached) _horizontal?.addListener(sync);
    }
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    state._buffer.addListener(sync);
    _vertical.addListener(sync);
    _horizontal?.addListener(sync);
    sync();
  }

  @override
  void detach() {
    state._buffer.removeListener(sync);
    _vertical.removeListener(sync);
    _horizontal?.removeListener(sync);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // 不建立新边界，让选区与外层文本框名称、值和动作合并成同一个节点。
    if (!state.disabled && state._interactive) config.textSelection = state._buffer.selection;
    // 把正文滚动能力并到文本框，保留读屏滚动，同时去掉中间的无名滚动边界。
    final primary = state._buffer.singleLine ? _horizontal : _vertical;
    final position = primary == null ? null : _position(primary);
    if (position != null) {
      if (position.maxScrollExtent > position.minScrollExtent) {
        config
          ..hasImplicitScrolling = true
          ..scrollPosition = position.pixels
          ..scrollExtentMin = position.minScrollExtent
          ..scrollExtentMax = position.maxScrollExtent;
      }
    }
    if (!state.disabled) {
      _scrollActions(config, _vertical);
      if (_horizontal case final horizontal?) _scrollActions(config, horizontal);
    }
  }

  void _scrollActions(SemanticsConfiguration config, ScrollController controller) {
    final position = _position(controller);
    if (position == null) return;
    void install(AxisDirection direction) {
      void scroll() => state._semanticScroll(controller, direction);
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

  ScrollPosition? _position(ScrollController controller) {
    if (!controller.hasClients) return null;
    // 重挂过渡时旧 Scrollable 到帧尾才解绑，语义跟随最新挂接的位置。
    final position = controller.positions.last;
    return position.hasContentDimensions ? position : null;
  }

  @override
  void performLayout() {
    super.performLayout();
    // 滚动范围在子视口布局后才确定，也可能在没有滚动通知时随尺寸变化。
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
