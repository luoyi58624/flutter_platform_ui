part of 'input.dart';

/// 输入框共用的值通道；文档、选区、焦点和输入法仍由 [Editable] 管理。
abstract class const _InputBase<D>({
  super.key,
  @override final D? value,
  @override final ValueNotifier<D>? modelValue,
  @override final ValueChanged<D>? onChanged,
  super.style,

  /// 在 [Tokens.input] 上按字段覆盖，端内配置使用当前设计的主题子类。
  final InputThemeData? themeData,
  super.minLine,
  super.maxLine,
  super.placeholder,
  super.inputConfiguration,
  super.obscuringCharacter,
  super.inlineRules,
  super.focusNode,
  super.readOnly,
  super.autofocus,
  super.tapRegionGroupId,
  super.disabled,
  super.onPressed,
  super.onFocus,
  super.onBlur,
  super.onKeyEvent,
  super.onAction,
}) extends Editable implements ModelValue<D> {
  this : assert(value == null || modelValue == null, 'value 与 modelValue 互斥，二选一');
}

/// 连接编辑草稿与模型值，输入法确认组字后才提交文本。
abstract class _InputBaseState<W extends _InputBase<D>, D> extends EditableState<W>
    with ModelValueMixin<W, D>, FormModelValueMixin<W, D>
    implements FormEditor {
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
  Style? get placeholderStyle => theme?.placeholderStyle ?? (_resolvedStyle == null ? _defaultPlaceholderStyle : null);

  @override
  CaretStyle? get caretStyle => theme?.caretStyle;

  @override
  Widget build(BuildContext context) {
    _reconcileEdit();
    final shared = StyleContext(context).getVar<InputThemeData>(Tokens.input);
    theme = shared?.merge(widget.themeData) ?? widget.themeData;
    _resolvedStyle = fieldStyle ?? theme?.style;
    return super.build(context);
  }

  /// 已计算好最终外观的子类直接传入，避免再读取、合并一次主题。
  @protected
  Widget buildWithTheme(BuildContext context, InputThemeData? resolved) {
    _reconcileEdit();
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
  // 文本先在编辑器中产生。记录本次提议（数字框可以提议 null），等父级构建后再核对。
  (D,)? _pendingEdit;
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
    _pendingEdit = null;
    _syncingContent = true;
    try {
      super.receiveValue(next);
      _textDirty = false;
      _reported = _toContent(value);
      replaceDocument(FlatDocument(_reported));
      // 输入框和首次挂载时一致：光标在新值末尾，不继承旧记录的选择范围。
      buffer.setSelection(.collapsed(offset: _reported.length));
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
    if (scheduler.schedulerPhase == .persistentCallbacks) {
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

    _submitEdit(_toValue(content));
  }

  /// 正文和失焦规整共用一次请求去重，避免父级回传前重复报告相同数值。
  void _submitEdit(D next) {
    if (widget.value != null) {
      // 同一帧连续输入再删除，也要报告最后一次输入；不要把上一次请求当成已提交的值。
      final pending = _pendingEdit;
      if (next == (pending == null ? value : pending.$1)) return;
      setState(() => _pendingEdit = (next,));
      return notifyChanged(next);
    }
    // “7 → - → 7” 最后一次没有值变化，但提交残稿时显示的错误仍应消失。
    if (next == value) {
      if (formError != null && _draftError == null) formState!.recheckError(formProp!);
      return;
    }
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
    if (_pendingEdit case (final requested,)) {
      _pendingEdit = null;
      if (value == requested) return;
    }
    // 只跳过本次编辑的回写，保留「1.」等草稿。onChanged 内再次改值仍要同步。
    if (_fromEdit) {
      _fromEdit = false;
      return;
    }
    _syncContent();
  }

  /// 即使父级没有重建，也要撤回未被接受的正文；组字与未完成的数字草稿不在这里提交。
  void _reconcileEdit() {
    final pending = _pendingEdit;
    if (pending == null || isComposing) return;
    _pendingEdit = null;
    if (pending.$1 != value) _syncContent();
  }

  /// 按当前 [value] 同步正文。失焦或步进规整草稿时，即使值没变也可主动调用。
  void _syncContent() {
    if (!mounted) return;
    _pendingEdit = null;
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
    buffer.replaceRange(diff.start, diff.end, diff.text, selection: .collapsed(offset: target.clamp(0, next.length)));
  }
}
