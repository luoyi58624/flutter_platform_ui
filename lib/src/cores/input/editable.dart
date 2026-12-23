part of 'input.dart';

/// 输入框共用的值通道；文档、选区、焦点和输入法仍由 [Editable] 管理。
abstract class _InputBase<D> extends Editable implements ModelValue<D> {
  const _InputBase({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    super.viewStyle,
    this.style,
    this.error = false,
    super.minLine,
    super.maxLine,
    super.placeholder,
    super.placeholderStyle,
    super.caretStyle,
    super.inputConfiguration,
    super.obscuringCharacter,
    super.inlineRules,
    super.focusNode,
    super.readOnly,
    super.autofocus,
    this.scrollController,
    super.tapRegionGroupId,
    super.disabled,
    super.onTapDown,
    super.onPressed,
    super.onDoubleTap,
    super.onLongPress,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.onAction,
  }) : assert(value == null || modelValue == null, 'value 与 modelValue 互斥，二选一');

  @override
  final D? value;

  @override
  final ValueNotifier<D>? modelValue;

  @override
  final ValueChanged<D>? onChanged;

  /// 指定滚动控制器：单行时控制横向，多行时控制纵向。
  final ScrollController? scrollController;

  /// 在默认外观和 [viewStyle] 之后合并的输入框样式。
  final Style? style;

  /// 强制显示错误边框；表单字段校验失败时也会显示。
  final bool error;
}

/// 连接编辑草稿与模型值，输入法确认组字后才提交文本。
abstract class _InputBaseState<W extends _InputBase<D>, D> extends EditableState<W>
    with ModelValueMixin<W, D>, FormModelValueMixin<W, D> {
  // 最近提交或从模型接收的文本。取消组字后不能把舍入过的显示值写回模型。
  late String _reported;
  bool _textDirty = false;
  bool _flushScheduled = false;
  bool _syncingContent = false;
  bool _fromEdit = false;

  @protected
  @override
  ScrollController? get verticalScrollController => widget.singleLine ? null : widget.scrollController;

  @protected
  @override
  ScrollController? get horizontalScrollController => widget.singleLine ? widget.scrollController : null;

  /// 模型值转为编辑文本。
  String _toContent(D value);

  /// 确认的编辑文本转为模型值。尚不能解析的草稿可返回当前 [value]。
  D _toValue(String content);

  /// 单行和多行沿用编辑器的自然行高，外观只提供留白，避免固定高度截断放大的文字。
  Style _defaultStyle(BuildContext context) {
    final colors = StyleContextAccess.read(context);
    final desktop = ComponentProvider.of(context).isDesktop;
    final invalid = widget.error || formError != null;
    final accent = invalid ? colors.error : colors.primary;
    return Style(
      fontSize: 14,
      lineHeight: 1.5,
      color: colors.currentColor,
      padding: desktop
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 7)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      borderRadius: widget.style?.clipPath != null || widget.viewStyle?.clipPath != null
          ? null
          : .circular(desktop ? 6 : 10),
      border: Border.all(borderColor: invalid ? accent : colors.currentColor.withValues(alpha: .24)),
      onFocusWithin: Style(border: Border.all(borderColor: accent)),
      onDisabled: const Style(opacity: .5, cursor: SystemMouseCursors.forbidden),
    );
  }

  @override
  Style get viewStyle => _style;
  late Style _style;

  @override
  Style get placeholderStyle => Style(color: _style.color?.withValues(alpha: .5)).merge(widget.placeholderStyle);

  @override
  Widget build(BuildContext context) {
    _style = _defaultStyle(context).merge(widget.viewStyle).merge(widget.style);
    return super.build(context);
  }

  @override
  void initState() {
    super.initState();
    _reported = buffer.text;
  }

  @protected
  @override
  EditableDocument createDocument() => FlatDocument(_toContent(value));

  @protected
  @override
  void didReplaceText(EditableEdit edit) {
    if (!_syncingContent) _textDirty = true;
  }

  @protected
  @override
  void didChangeEditing() => _flushText();

  // 组字确认时可能只清除组合范围，不再替换正文，因此从编辑变化而非替换回调提交。
  void _flushText() {
    if (!_textDirty || _syncingContent || isComposing) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      // 构建期间的多次编辑合并到帧尾，届时重新检查组字状态和最新正文。
      if (_flushScheduled) return;
      _flushScheduled = true;
      scheduler.addPostFrameCallback((_) {
        if (!mounted) return;
        _flushScheduled = false;
        _flushText();
      });
      return;
    }

    _textDirty = false;
    final content = buffer.text;
    if (content == _reported) return;
    _reported = content;

    final next = _toValue(content);
    _fromEdit = true;
    try {
      setValue(next);
    } finally {
      _fromEdit = false;
    }
  }

  @protected
  @override
  void didChangeValue(D previous) {
    // 只跳过本次编辑的回写，保留「1.」等草稿。onChanged 内再次改值仍要同步。
    if (_fromEdit) {
      _fromEdit = false;
      return;
    }
    _syncContent();
  }

  /// 按当前 [value] 同步正文。失焦或步进规整草稿时，即使值没变也可主动调用。
  void _syncContent() {
    if (!mounted) return;
    final next = _toContent(value);
    _syncingContent = true;
    try {
      // 结束组字也会触发编辑通知，不要把被外部值覆盖的候选写回模型。
      if (isComposing) buffer.finishImeComposition();
      _textDirty = false;
      final previous = buffer.text;
      if (previous != next) _replaceChanged(previous, next);
      _reported = next;
    } finally {
      _syncingContent = false;
    }
  }

  // 只替换差异片段，保留撤销历史。光标在片段之后随长度差平移，在片段内则落到新内容末尾。
  void _replaceChanged(String previous, String next) {
    final diff = editableDiff(previous, next);
    final caret = buffer.selection.extentOffset;
    final target = caret <= diff.start
        ? caret
        : caret >= diff.end
        ? caret + next.length - previous.length
        : diff.start + diff.text.length;
    buffer.replaceRange(
      diff.start,
      diff.end,
      diff.text,
      selection: TextSelection.collapsed(offset: target.clamp(0, next.length)),
    );
  }
}
