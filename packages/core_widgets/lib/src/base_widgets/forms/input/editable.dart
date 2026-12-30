part of 'input.dart';

/// 输入框共用的值通道；文档、选区、焦点和输入法仍由 [Editable] 管理。
abstract class _InputBase<D> extends Editable implements ModelValue<D> {
  const _InputBase({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    super.style,
    this.themeData,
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

  /// 局部外观，在 [Tokens.input] 上按字段覆盖。
  final InputThemeData? themeData;

  @override
  final D? value;

  @override
  final ValueNotifier<D>? modelValue;

  @override
  final ValueChanged<D>? onChanged;
}

/// 连接编辑草稿与模型值，输入法确认组字后才提交文本。
abstract class _InputBaseState<W extends _InputBase<D>, D> extends EditableState<W>
    with ModelValueMixin<W, D>, FormModelValueMixin<W, D>
    implements FormEditor {
  static const _defaultStyle = Style(
    minHeight: 40,
    padding: .symmetric(horizontal: 10, vertical: 8),
    color: .new(0xff24324a),
    bgColor: .new(0xffffffff),
    border: .all(borderColor: .new(0xffc2cddd)),
    borderRadius: .all(.circular(6)),
    onFocus: .new(border: .all(borderColor: .new(0xff2861dd))),
    onDisabled: .new(bgColor: .new(0xfff4f7fc), opacity: .6),
  );

  /// 输入框和数字框使用同一套正文、占位与光标样式。
  @protected
  InputThemeData? theme;

  /// 数字字段可在通用外观之前选用数字框自己的样式。
  @protected
  Style? get fieldStyle => widget.style;

  Style? _resolvedStyle;

  @override
  Style? get style => _resolvedStyle ?? _defaultStyle;

  @override
  Style? get placeholderStyle =>
      widget.placeholderStyle ??
      theme?.placeholderStyle ??
      (_resolvedStyle == null ? const .new(color: .new(0xff687991)) : null);

  @override
  CaretStyle? get caretStyle => widget.caretStyle ?? theme?.caretStyle;

  @override
  Widget build(BuildContext context) {
    final shared = StyleContext(context).getVar<InputThemeData>(Tokens.input);
    theme = shared?.merge(widget.themeData) ?? widget.themeData;
    _resolvedStyle = fieldStyle ?? theme?.style;
    return super.build(context);
  }

  /// 已计算好最终外观的子类直接传入，避免再读取、合并一次主题。
  @protected
  Widget buildWithTheme(BuildContext context, InputThemeData? resolved) {
    theme = resolved;
    _resolvedStyle = resolved?.style ?? widget.style;
    return super.build(context);
  }

  // 最近提交或从模型接收的文本。取消组字后不能把舍入过的显示值写回模型。
  late String _reported;
  bool _textDirty = false;
  bool _flushScheduled = false;
  bool _syncingContent = false;
  bool _fromEdit = false;
  Object? _binding;

  /// 显式 value 是同一输入源的受控更新；更换通知器或表单字段则是另一份文档。
  Object? get _source => formBound ? (formState!.resetIdentity, formProp!) : widget.modelValue;

  /// 模型值转为编辑文本。
  String _toContent(D value);

  /// 确认的编辑文本转为模型值。尚不能解析的草稿可返回当前 [value]。
  D _toValue(String content);

  @override
  void initState() {
    super.initState();
    _reported = buffer.text;
    _binding = _source;
  }

  @protected
  @override
  EditableDocument createDocument() => FlatDocument(_toContent(value));

  /// 同值通知通常要保留「1.」和输入法候选，只有重置、换绑才强制恢复模型正文。
  @protected
  @override
  void receiveValue(D next) {
    final binding = _source;
    if (_binding == binding) return super.receiveValue(next);
    // 同值换绑也要切断旧选区、组字、异步粘贴与撤销，防止跨记录写回。
    _binding = binding;
    _syncingContent = true;
    try {
      super.receiveValue(next);
      _textDirty = false;
      _reported = _toContent(value);
      replaceDocument(FlatDocument(_reported));
      // 输入框和首次挂载时一致：光标在新值末尾，不继承旧记录的选择范围。
      buffer.setSelection(TextSelection.collapsed(offset: _reported.length));
    } finally {
      _syncingContent = false;
    }
  }

  /// 仅检查不能写回模型的中间态，业务规则仍由表单对已确认的值执行。
  String? get _draftError => null;

  @override
  @internal
  void focusFormError() {
    if (!disabled && !readOnly) requestEditorFocus();
  }

  @override
  @internal
  String? prepareFormSubmit() {
    if (!mounted || !hasCurrentFormValue || _binding != (formState!.resetIdentity, formProp!)) return null;
    final error = _draftError;
    if (error != null) return error;
    buffer.finishImeComposition();
    _flushText();
    return null;
  }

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
    // “7 → - → 7” 最后一次没有值变化，但提交残稿时显示的错误仍应消失。
    if (next == value && formError != null && _draftError == null) formState!.recheckError(formProp!);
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
    if (_syncingContent) return;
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
      // 外部覆盖、清除和重置不是确认：先丢弃候选，撤销只能回到上一次真实输入。
      if (isComposing) buffer.finishImeComposition(commit: false);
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
