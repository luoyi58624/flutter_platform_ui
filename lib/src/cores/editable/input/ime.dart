part of '../index.dart';

/// 平台输入法连接。
///
/// 同步范围由 [ElEditableViewState.imeWindow] 决定：缺省是选区附近若干行组成的窗口，而不是全文，
/// 大文档里移动光标或选区时，每次同步的数据量与文档规模无关；短文本的编辑器可以改为同步全文。
/// 窗口内的偏移加上 [_windowStart] 即全文偏移，全文同步时 [_windowStart] 为 0。
final class _Ime with TextInputClient, DeltaTextInputClient implements AutofillClient {
  _Ime(this.state);

  final ElEditableViewState state;
  TextInputConnection? _connection;
  TextEditingValue _remote = TextEditingValue.empty;
  int _windowStart = 0;
  // 远端只知道裁剪后的选区，替换时必须用同一快照里的完整范围扩回文档。
  TextSelection _pushedSelection = const TextSelection.collapsed(offset: -1);
  int _cachedTextRevision = -1;
  TextRange? _cachedTextWindow;
  String? _cachedText;
  bool _applying = false;
  List<Object?> _sent = const [];
  bool _shown = false;
  bool _configuredObscure = false;
  bool _reconnectPending = false;
  final _barListeners = <ScrollbarPainter, VoidCallback>{};
  final _seenBars = <ScrollbarPainter>{};

  void _watchScrollbar(ScrollbarPainter painter) {
    _seenBars.add(painter);
    if (_barListeners.containsKey(painter)) return;
    Object signature() => (
      painter.thickness,
      painter.crossAxisMargin,
      painter.padding,
      painter.scrollbarOrientation,
      painter.textDirection,
    );
    var previous = signature();
    void changed() {
      final current = signature();
      if (previous == current) return;
      previous = current;
      if (state.mounted && attached) state._scheduleGeometry();
    }

    _barListeners[painter] = changed;
    painter.addListener(changed);
  }

  void _releaseUnusedBars() {
    for (final painter in _barListeners.keys.where((painter) => !_seenBars.contains(painter)).toList()) {
      painter.removeListener(_barListeners.remove(painter)!);
    }
  }

  EditBuffer get _buffer => state._buffer;

  bool get attached => _connection?.attached ?? false;

  void attach() {
    if (state._usesDocumentSelection || attached) return;
    final configuration = _configuration();
    _sent = _signature(configuration);
    _configuredObscure = configuration.obscureText;
    // 位于自动填充分组内时由分组建立连接，同组字段一并上报给平台。
    final scope = configuration.autofillConfiguration.enabled ? currentAutofillScope : null;
    _connection = scope?.attach(this, configuration) ?? TextInput.attach(this, configuration);
    syncStyle();
    _push();
  }

  void show() {
    if (state._usesDocumentSelection) return;
    attach();
    _connection!.show();
    _shown = true;
  }

  void close() {
    if (attached) _connection!.close();
    _connection = null;
    _shown = false;
    _seenBars.clear();
    _releaseUnusedBars();
    _cachedText = null;
    _cachedTextWindow = null;
    _cachedTextRevision = -1;
    _pushedSelection = const TextSelection.collapsed(offset: -1);
  }

  void dispose() {
    close();
    _group?.unregister(_registeredId);
    _group = null;
  }

  void _reconnect() {
    final shown = _shown;
    close();
    if (shown) {
      show();
    } else {
      attach();
    }
    state._scheduleGeometry();
  }

  /// 配置确有变化才通知平台；部分平台收到新配置会重启输入，逐帧下发会打断组合。
  void updateConfiguration() {
    if (!attached) return;
    final configuration = _configuration();
    final signature = _signature(configuration);
    if (listEquals(signature, _sent)) return;
    if (kIsWeb && configuration.obscureText != _configuredObscure) {
      // 当前 Web 引擎的 updateConfig 不会将 password 类型恢复为 text。
      // 仅在密码类型变化时重接，放在帧后确认组字，保留编辑值、选区和显示状态。
      if (!_reconnectPending) {
        _reconnectPending = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _reconnectPending = false;
          if (!state.mounted || !attached || _configuration().obscureText == _configuredObscure) return;
          _buffer.finishImeComposition();
          _reconnect();
        });
        WidgetsBinding.instance.scheduleFrame();
      }
      return;
    }
    _sent = signature;
    _connection!.updateConfig(configuration);
  }

  TextInputConfiguration _configuration() {
    final single = _buffer.singleLine;
    final base =
        state.inputConfiguration ??
        state.defaultInputConfiguration ??
        TextInputConfiguration(
          inputType: single ? TextInputType.text : TextInputType.multiline,
          inputAction: single ? TextInputAction.done : TextInputAction.newline,
        );
    return base.copyWith(
      // 多视图下引擎校验目标视图，缺少 viewId 时桌面端无法建立连接。
      viewId: View.maybeOf(state.context)?.viewId,
      obscureText: state._obscured,
      readOnly: state.readOnly,
      enableInteractiveSelection: state.enableInteractiveSelection,
      // Web 的增量推导依赖 beforeinput，部分输入方式不触发，那里使用整值通道。
      enableDeltaModel: !kIsWeb,
    );
  }

  static List<Object?> _signature(TextInputConfiguration c) => [
    c.inputType,
    c.inputAction,
    c.actionLabel,
    c.keyboardAppearance,
    c.textCapitalization,
    c.smartDashesType,
    c.smartQuotesType,
    c.autocorrect,
    c.enableSuggestions,
    c.enableInteractiveSelection,
    c.enableIMEPersonalizedLearning,
    c.obscureText,
    c.readOnly,
    c.autofillConfiguration.enabled,
    c.autofillConfiguration.hintText,
    ...c.autofillConfiguration.autofillHints,
    null,
    ...c.allowedMimeTypes,
    null,
    ...?c.hintLocales,
  ];

  void syncStyle() {
    if (!attached) return;
    final config = state._scopeOrNull?.config;
    if (config == null) return;
    _connection!.updateStyle(
      TextInputStyle(
        fontFamily: config.style.fontFamily,
        fontSize: config.style.fontSize,
        fontWeight: config.style.fontWeight,
        textDirection: config.direction,
        textAlign: config.align,
      ),
    );
  }

  /// 输入法候选窗跟随光标与组合范围。
  void syncGeometry(({RenderEditableLine render, Rect rect})? geometry) {
    if (!attached) return;
    final viewport = state._editableLayout;
    final outer = state._box;
    if (viewport == null || outer == null) return;
    _seenBars.clear();
    final region = state._platformInputRect(viewport);
    _releaseUnusedBars();
    final transform = viewport.getTransformTo(null)..multiply(Matrix4.translationValues(region.left, region.top, 0));
    final caret = geometry == null ? null : state._transformCaret(geometry, viewport).shift(-region.topLeft);
    _connection!.setEditableSizeAndTransform(region.size, transform);
    if (caret != null) _connection!.setCaretRect(caret);
    final composing = state.rectsForRange(_buffer.composing, global: false);
    final rect = composing.isEmpty
        ? caret
        : MatrixUtils.transformRect(
            outer.getTransformTo(viewport),
            composing.reduce((a, b) => a.expandToInclude(b)),
          ).shift(-region.topLeft);
    if (rect != null) _connection!.setComposingRect(rect);
  }

  // --- 窗口 -------------------------------------------------------------

  static const _maxWindowLines = 32;
  static const _maxWindowCodeUnits = editableImeMaxCodeUnits;

  // 普通选区取相邻行；大选区只给平台活动端附近的有限上下文。
  // 真实范围留在编辑引擎，不能为了输入法把用户选区缩成可见窗口。
  /// 选区与组字所在行上下各一行组成的窗口，受行数和字符数预算限制。
  TextRange selectionWindow() {
    final buffer = _buffer;
    final selection = buffer.selection;
    final composing = buffer.composing;
    final hasComposing = buffer.hasActiveImeComposition;
    var from = selection.start, to = selection.end;
    if (hasComposing) {
      from = math.min(from, composing.start);
      to = math.max(to, composing.end);
    }
    var first = math.max(0, buffer.lineAtOffset(from) - 1);
    var last = math.min(buffer.lineCount - 1, buffer.lineAtOffset(to) + 1);
    if (last - first + 1 > _maxWindowLines) {
      var requiredFirst = buffer.lineAtOffset(selection.extentOffset);
      var requiredLast = requiredFirst;
      if (hasComposing) {
        requiredFirst = math.min(requiredFirst, buffer.lineAtOffset(composing.start));
        requiredLast = math.max(requiredLast, buffer.lineAtOffset(composing.end));
      }
      final spare = math.max(0, _maxWindowLines - (requiredLast - requiredFirst + 1));
      first = math.max(first, requiredFirst - spare ~/ 2);
      last = math.min(last, requiredLast + spare - spare ~/ 2);
    }
    final lower = buffer.lineRange(first).start;
    var upper = buffer.lineRange(last).end;
    // 行尾停在换行符之前；CRLF 是一个字素，窗口不能把 \r 与 \n 分给两侧。
    if (upper > 0 && upper < buffer.length && buffer.getText(upper - 1, upper) == '\r') upper++;
    if (upper - lower <= _maxWindowCodeUnits) return TextRange(start: lower, end: upper);

    var requiredStart = selection.extentOffset.clamp(lower, upper);
    var requiredEnd = requiredStart;
    if (hasComposing) {
      requiredStart = math.min(requiredStart, composing.start);
      requiredEnd = math.max(requiredEnd, composing.end);
    }
    final requiredLength = requiredEnd - requiredStart;
    // 活动 composing 和不可分割字素完整性优先，不能截断平台正在编辑的候选。
    if (requiredLength >= _maxWindowCodeUnits) {
      return TextRange(
        start: _imeGraphemeAt(buffer, requiredStart).start,
        end: _imeGraphemeAt(buffer, requiredEnd).end,
      );
    }
    final spare = _maxWindowCodeUnits - requiredLength;
    var start = math.max(lower, requiredStart - spare ~/ 2);
    var end = math.min(upper, requiredEnd + spare - (requiredStart - start));
    start = math.max(lower, end - _maxWindowCodeUnits);
    start = _imeGraphemeAt(buffer, start).start;
    end = _imeGraphemeAt(buffer, end).end;

    // 向外补齐字素后，按完整字素收回余量；不能从候选或光标所在字素中间切开。
    while (end - start > _maxWindowCodeUnits) {
      final before = requiredStart - start;
      final after = end - requiredEnd;
      if (before >= after && before > 0) {
        final next = _imeGraphemeAt(buffer, start + 1).end;
        if (next <= requiredStart) {
          start = next;
          continue;
        }
      }
      if (after > 0) {
        final previous = _imeGraphemeAt(buffer, end - 1).start;
        if (previous >= requiredEnd) {
          end = previous;
          continue;
        }
      }
      if (before > 0) {
        final next = _imeGraphemeAt(buffer, start + 1).end;
        if (next <= requiredStart) {
          start = next;
          continue;
        }
      }
      break;
    }
    return TextRange(start: start, end: end);
  }

  String _textIn(TextRange window) {
    final buffer = _buffer;
    if (_cachedTextRevision != buffer.docRevision || _cachedTextWindow != window || _cachedText == null) {
      _cachedText = buffer.getText(window.start, window.end);
      _cachedTextRevision = buffer.docRevision;
      _cachedTextWindow = window;
    }
    return _cachedText!;
  }

  TextEditingValue _valueIn(TextRange window) {
    final buffer = _buffer;
    final length = window.end - window.start;
    final selection = buffer.selection;
    final composing = buffer.composing;
    return TextEditingValue(
      text: _textIn(window),
      selection: selection.copyWith(
        baseOffset: (selection.baseOffset - window.start).clamp(0, length),
        extentOffset: (selection.extentOffset - window.start).clamp(0, length),
        affinity: state._scopeOrNull?.caretAfterTrailing == true ? TextAffinity.downstream : selection.affinity,
      ),
      composing: buffer.hasActiveImeComposition && composing.start >= window.start && composing.end <= window.end
          ? TextRange(start: composing.start - window.start, end: composing.end - window.start)
          : TextRange.empty,
    );
  }

  void _push() {
    if (!attached) return;
    final window = state.imeWindow();
    _send(window.start, _valueIn(window));
  }

  void _send(int start, TextEditingValue value) {
    _windowStart = start;
    _remote = value;
    _pushedSelection = _buffer.selection;
    _connection!.setEditingState(_remote);
  }

  /// 正文或选区变化后对齐平台；平台自己发起的修改不回推。
  void sync() {
    if (!attached || _applying) return;
    // Windows 的 setEditingState 只能清除引擎的组字范围，不能关闭系统候选窗。
    // 点击换光标等本地操作结束组字时，用 clearClient 同时结束系统组字，避免整串候选再次插入。
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.windows &&
        state.focused &&
        !_remote.composing.isCollapsed &&
        !_buffer.hasActiveImeComposition) {
      return _reconnect();
    }
    final window = state.imeWindow();
    final value = _valueIn(window);
    if (window.start != _windowStart || value != _remote) {
      _send(window.start, value);
    } else {
      // 范围在窗口外延长时，投影可能相同，但下一笔替换仍须覆盖最新完整选区。
      _pushedSelection = _buffer.selection;
    }
  }

  // --- 平台回调 ---------------------------------------------------------

  @override
  TextEditingValue? get currentTextEditingValue => _remote;

  @override
  AutofillScope? get currentAutofillScope => _group;

  AutofillGroupState? _group;
  String _registeredId = '';

  /// 随所在分组变化登记或注销；未启用自动填充的字段不登记。
  ///
  /// 登记时记下标识，卸载阶段注销不能再回到元素树读取配置。
  void updateAutofillGroup(AutofillGroupState? group) {
    final autofill = textInputConfiguration.autofillConfiguration;
    final next = autofill.enabled ? group : null;
    if (identical(next, _group) && autofill.uniqueIdentifier == _registeredId) return;
    _group?.unregister(_registeredId);
    _group = next;
    _registeredId = autofill.uniqueIdentifier;
    next?.register(this);
  }

  @override
  String get autofillId => textInputConfiguration.autofillConfiguration.uniqueIdentifier;

  @override
  TextInputConfiguration get textInputConfiguration => _configuration();

  // 回填的是整段内容，按用户输入处理，照常执行长度上限和格式化规则。
  @override
  void autofill(TextEditingValue newEditingValue) {
    if (state.readOnly) return;
    _buffer.applyInput(0, _buffer.length, newEditingValue.text, selection: newEditingValue.selection);
  }

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> textEditingDeltas) {
    if (textEditingDeltas.isEmpty) return;
    var value = _remote;
    ({int start, int end, String text})? edit;
    var textEdits = 0;
    var replacementEnd = 0;
    var replacesProjectedSelection = false;
    for (final delta in textEditingDeltas) {
      // 整批先在冻结的平台窗口上演算，不能把中间态通知成另一轮用户选择。
      if (delta.oldText != value.text) return _push();
      final nextEdit = switch (delta) {
        TextEditingDeltaInsertion() => (
          start: delta.insertionOffset,
          end: delta.insertionOffset,
          text: delta.textInserted,
        ),
        TextEditingDeltaDeletion() => (start: delta.deletedRange.start, end: delta.deletedRange.end, text: ''),
        TextEditingDeltaReplacement() => (
          start: delta.replacedRange.start,
          end: delta.replacedRange.end,
          text: delta.replacementText,
        ),
        _ => null,
      };
      value = delta.apply(value);
      if (nextEdit == null) continue;
      textEdits++;
      if (textEdits == 1) {
        edit = nextEdit;
        replacesProjectedSelection = nextEdit.start <= _remote.selection.start && nextEdit.end >= _remote.selection.end;
        replacementEnd = nextEdit.start + nextEdit.text.length;
      } else if (replacesProjectedSelection && nextEdit.start >= edit!.start && nextEdit.end <= replacementEnd) {
        // 同批候选可以继续改写刚插入的文字，最终仍是对原选区的一次替换。
        replacementEnd += nextEdit.text.length - (nextEdit.end - nextEdit.start);
      } else {
        replacesProjectedSelection = false;
      }
    }
    if (textEdits > 1) {
      if (_selectionBeyondWindow) {
        // 窗口外的大选区只接受可证明落在同一替换范围内的批次。
        if (!replacesProjectedSelection) return _push();
        edit = (start: edit!.start, end: edit.end, text: value.text.substring(edit.start, replacementEnd));
      } else {
        edit = null;
      }
    }
    _applyRemoteValue(value, edit: edit);
  }

  @override
  void updateEditingValue(TextEditingValue value) => _applyRemoteValue(value);

  bool get _selectionBeyondWindow =>
      _pushedSelection.isValid &&
      !_pushedSelection.isCollapsed &&
      (_pushedSelection.start < _windowStart || _pushedSelection.end > _windowStart + _remote.text.length);

  static bool _sameOffsets(TextSelection a, TextSelection b) =>
      a.baseOffset == b.baseOffset && a.extentOffset == b.extentOffset;

  TextRange? _inlineDeletion(TextEditingValue value, ({int start, int end, String text})? edit) {
    if (state._scopeOrNull?.config.inlineRules.isNotEmpty != true ||
        _buffer.hasActiveImeComposition ||
        !value.composing.isCollapsed ||
        _selectionBeyondWindow ||
        !_remote.selection.isValid ||
        !_remote.selection.isCollapsed ||
        !value.selection.isValid ||
        !value.selection.isCollapsed) {
      return null;
    }
    final removed = _remote.text.length - value.text.length;
    if (removed <= 0) return null;
    final start = value.selection.extentOffset, end = start + removed;
    final caret = _remote.selection.extentOffset;
    if (end > _remote.text.length || (caret != start && caret != end)) return null;

    // 安卓或 iOS 仍按原文发送退格。先用旧光标和新光标验证确实是相邻字符的删除，
    // 只在整块组件会被留下半截时才扩大原文区间。
    final original = TextRange(start: _windowStart + start, end: _windowStart + end);
    final expanded = state._expandInlineRange(original);
    if (expanded == original) return null;
    if (edit != null && (edit.start != start || edit.end != end || edit.text.isNotEmpty)) return null;
    return _remote.text.replaceRange(start, end, '') == value.text ? expanded : null;
  }

  void _applyRemoteValue(TextEditingValue value, {({int start, int end, String text})? edit}) {
    if (state.readOnly) {
      // Web 只读输入仍需原生选区与复制；平台只能改变选区，不能回写正文。
      if (state._useNativeContextMenu && value.text == _remote.text && value.selection.isValid) {
        _remote = value;
        _buffer.setSelection(
          TextSelection(
            baseOffset: _windowStart + value.selection.baseOffset,
            extentOffset: _windowStart + value.selection.extentOffset,
            affinity: value.selection.affinity,
            isDirectional: value.selection.isDirectional,
          ),
        );
      }
      return _push();
    }
    final buffer = _buffer;
    final composing = value.composing.isValid && !value.composing.isCollapsed ? value.composing : TextRange.empty;
    value = value.copyWith(composing: composing);
    // Typed delta 的相同文本替换仍可能代表删除窗口之外的选区，不能当回声吞掉。
    if (value == _remote && edit == null) return;
    final old = _remote;
    final start = _windowStart;
    final beyondWindow = _selectionBeyondWindow;
    final textUnchanged = edit == null && old.text == value.text;
    var change = edit ?? _diff(old.text, value.text);
    var documentStart = start + change.start;
    var documentEnd = start + change.end;
    var mappingBase = start;
    // 平台窗口只有数字。单位后的退格会被平台描述为删除末位数字，须推回真实草稿。
    if (state._scopeOrNull?.caretAfterTrailing == true &&
        change.text.isEmpty &&
        documentEnd == buffer.length &&
        documentStart < documentEnd) {
      return _push();
    }

    if (beyondWindow && !textUnchanged) {
      var replacesSelection = edit != null && edit.start <= old.selection.start && edit.end >= old.selection.end;
      if (edit == null) {
        // 整值通道先按原选区外的前后缀识别替换，不能让最小 diff 吃掉相同字符，
        // 否则重复文字、退格和输入新候选都会只修改窗口里的一部分。
        final prefixLength = old.selection.start;
        final tailLength = old.text.length - old.selection.end;
        final insertedLength = value.text.length - prefixLength - tailLength;
        replacesSelection =
            insertedLength >= 0 &&
            value.text.startsWith(old.text.substring(0, prefixLength)) &&
            value.text.endsWith(old.text.substring(old.selection.end));
        if (replacesSelection) {
          change = (
            start: old.selection.start,
            end: old.selection.end,
            text: value.text.substring(prefixLength, prefixLength + insertedLength),
          );
        }
      }
      if (replacesSelection || edit == null) {
        // 整值更新也可能同时改写投影选区外的字符；这时保留最小 diff 的额外范围，
        // 并补回窗口外被选中的正文，不能只删除平台看见的那一小截。
        documentStart = math.min(_pushedSelection.start, start + change.start);
        documentEnd = math.max(_pushedSelection.end, start + change.end);
        mappingBase = documentStart - change.start;
      }
    }

    final selection = value.selection.isValid
        ? value.selection.copyWith(
            baseOffset: value.selection.baseOffset + mappingBase,
            extentOffset: value.selection.extentOffset + mappingBase,
          )
        : composing.isCollapsed
        ? buffer.selection
        : TextSelection.collapsed(offset: composing.end + mappingBase);
    // 远端回传的是裁剪后的影子范围；端点未变的纯回声不能收缩真实的大选区。
    var nextSelection = textUnchanged && beyondWindow && _sameOffsets(value.selection, old.selection)
        ? buffer.selection
        : selection;
    if (!textUnchanged && state._scopeOrNull?.config.trailing != null) {
      // 输入的文字始终插入可写区，光标回到新数字之后、只读文字之前。
      nextSelection = nextSelection.copyWith(affinity: TextAffinity.downstream);
    }
    if (textUnchanged && !beyondWindow && composing.isCollapsed && !buffer.hasActiveImeComposition) {
      nextSelection = state._alignInlineSelection(
        nextSelection,
        previousOffset: _pushedSelection.isCollapsed ? _pushedSelection.extentOffset : null,
      );
    }
    final nextComposing = composing.isCollapsed
        ? TextRange.empty
        : TextRange(start: composing.start + mappingBase, end: composing.end + mappingBase);
    final inlineDeletion = _inlineDeletion(value, edit);
    _applying = true;
    try {
      if (inlineDeletion != null) {
        buffer.applyInput(
          inlineDeletion.start,
          inlineDeletion.end,
          '',
          selection: TextSelection.collapsed(offset: inlineDeletion.start, affinity: nextSelection.affinity),
        );
      } else if (textUnchanged && nextComposing == buffer.composing) {
        buffer.setSelection(nextSelection, keepComposing: true);
      } else if (textUnchanged && composing.isCollapsed) {
        // 组合不带文字修改地结束，候选文字在这里补走输入规则。
        buffer.setSelection(nextSelection);
      } else {
        buffer.applyInput(documentStart, documentEnd, change.text, selection: nextSelection, composing: nextComposing);
      }
    } finally {
      _applying = false;
    }
    // 应用规则或跨窗口替换可能改变了窗口起点；用同一预算重新建立双方坐标。
    final window = state.imeWindow();
    final synced = _valueIn(window);
    if (window.start == start && synced == value) {
      _remote = value;
      _pushedSelection = buffer.selection;
    } else {
      _send(window.start, synced);
    }
  }

  static ({int start, int end, String text}) _diff(String from, String to) {
    final limit = math.min(from.length, to.length);
    var prefix = 0;
    while (prefix < limit && from.codeUnitAt(prefix) == to.codeUnitAt(prefix)) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < limit - prefix &&
        from.codeUnitAt(from.length - 1 - suffix) == to.codeUnitAt(to.length - 1 - suffix)) {
      suffix++;
    }
    return (start: prefix, end: from.length - suffix, text: to.substring(prefix, to.length - suffix));
  }

  @override
  void performAction(TextInputAction action) => state._performAction(action);

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  @override
  void connectionClosed() {
    if (_connection == null) return;
    _connection!.connectionClosedReceived();
    _connection = null;
    if (state.mounted) state._focusNode.unfocus();
  }

  @override
  void didChangeInputControl(TextInputControl? oldControl, TextInputControl? newControl) {
    if (state._focused && attached) {
      oldControl?.hide();
      if (state._showInputOnFocus) newControl?.show();
    }
  }

  // macOS 的标准键绑定经输入通道送达，交给键盘层自己的动作。
  @override
  void performSelector(String selectorName) {
    if (state.mounted) state._runSelector(selectorName);
  }
}

/// 平台输入法单次同步的字符预算（UTF-16 code unit）。
///
/// 窗口同步时窗口不超过这个长度；整篇同步的编辑器在全文不超过它时同步全文，超过时回落到窗口。
const editableImeMaxCodeUnits = 16 * 1024;

/// 在边界附近分块查询字素，不能为了截取小窗口先读取整条超长逻辑行。
/// 普通文本只读取几百个字符；跨块的组合字素或 RI 串才继续寻找确定边界。
({int start, int end}) _imeGraphemeAt(EditBuffer buffer, int offset) {
  final length = buffer.length;
  if (offset <= 0 || offset >= length) return (start: offset.clamp(0, length), end: offset.clamp(0, length));
  var beforeExtent = 256, afterExtent = 256;
  var start = math.max(0, offset - beforeExtent);
  var end = math.min(length, offset + afterExtent);
  while (true) {
    while (start > 0 && _imeBoundaryDependsOnPrefix(buffer, start)) {
      beforeExtent *= 2;
      start = math.max(0, offset - beforeExtent);
    }
    while (end < length && _imeBoundaryDependsOnPrefix(buffer, end)) {
      afterExtent *= 2;
      end = math.min(length, offset + afterExtent);
    }
    final text = buffer.getText(start, end);
    final boundary = CharacterBoundary(text);
    final local = offset - start;
    final leading = boundary.getLeadingTextBoundaryAt(local) ?? text.length;
    final trailing = boundary.getTrailingTextBoundaryAt(local - 1) ?? 0;
    // Unicode 仍由框架判定。即使预检查不认识某类扩展字符，触及查询块边缘
    // 的字素也必须继续补齐；倍增让超长单字素的累计读取保持线性。
    final extendBefore = leading == 0 && start > 0;
    final extendAfter = trailing == text.length && end < length;
    if (!extendBefore && !extendAfter) return (start: start + leading, end: start + trailing);
    if (extendBefore) {
      beforeExtent *= 2;
      start = math.max(0, offset - beforeExtent);
    }
    if (extendAfter) {
      afterExtent *= 2;
      end = math.min(length, offset + afterExtent);
    }
  }
}

bool _imeBoundaryDependsOnPrefix(EditBuffer buffer, int offset) {
  final before = buffer.getText(math.max(0, offset - 2), offset);
  final after = buffer.getText(offset, math.min(buffer.length, offset + 2));
  final left = before.codeUnitAt(before.length - 1), right = after.codeUnitAt(0);
  if (left >= 0xd800 && left <= 0xdbff && right >= 0xdc00 && right <= 0xdfff) return true;
  final previous = before.runes.last, next = after.runes.first;
  if (previous == 0x0d && next == 0x0a) return true;
  if (_imeIsPrepend(previous)) return true;
  // ASCII 不依赖左侧的组合/连接历史，可在重复的 a + combining mark 之间及时停下。
  if (next <= 0x7f) return false;
  if (next == 0x200c ||
      next == 0x200d ||
      next >= 0x1f3fb && next <= 0x1f3ff ||
      next >= 0xe0020 && next <= 0xe007f ||
      _imeUnicodeMark.hasMatch(String.fromCharCode(next))) {
    return true;
  }
  if (previous == 0x200d || _imeUnicodeMark.hasMatch(String.fromCharCode(previous))) return true;
  if (previous >= 0x1f1e6 && previous <= 0x1f1ff && next >= 0x1f1e6 && next <= 0x1f1ff) return true;
  final leftHangul = _imeHangulKind(previous), rightHangul = _imeHangulKind(next);
  return switch (leftHangul) {
    1 => rightHangul == 1 || rightHangul == 2 || rightHangul == 4 || rightHangul == 5,
    2 || 4 => rightHangul == 2 || rightHangul == 3,
    3 || 5 => rightHangul == 3,
    _ => false,
  };
}

// Prepend、Hangul 和区域指示符的上下文可能跨过查询块，交给 CharacterBoundary
// 分词前先补足这些前缀；这里仅决定是否继续读取，不自行替代 Unicode 分词规则。
bool _imeIsPrepend(int rune) =>
    rune >= 0x0600 && rune <= 0x0605 ||
    rune == 0x06dd ||
    rune == 0x070f ||
    rune >= 0x0890 && rune <= 0x0891 ||
    rune == 0x08e2 ||
    rune == 0x0d4e ||
    rune == 0x110bd ||
    rune == 0x110cd ||
    rune >= 0x111c2 && rune <= 0x111c3 ||
    rune == 0x1193f ||
    rune == 0x11941 ||
    rune == 0x11a3a ||
    rune >= 0x11a84 && rune <= 0x11a89 ||
    rune == 0x11d46 ||
    rune == 0x11f02 ||
    rune >= 0x13430 && rune <= 0x1343f;

int _imeHangulKind(int rune) {
  if (rune >= 0x1100 && rune <= 0x115f || rune >= 0xa960 && rune <= 0xa97c) return 1;
  if (rune >= 0x1160 && rune <= 0x11a7 || rune >= 0xd7b0 && rune <= 0xd7c6) return 2;
  if (rune >= 0x11a8 && rune <= 0x11ff || rune >= 0xd7cb && rune <= 0xd7fb) return 3;
  if (rune >= 0xac00 && rune <= 0xd7a3) return (rune - 0xac00) % 28 == 0 ? 4 : 5;
  return 0;
}

final _imeUnicodeMark = RegExp(r'^\p{M}$', unicode: true);
