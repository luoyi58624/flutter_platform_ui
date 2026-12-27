part of 'text_editor.dart';

/// 带行内字符格式的文档编辑器。使用 [GlobalKey] 取得 [WinRichEditBoxState] 调用格式命令。
///
/// [initialRuns] 按起点升序、不重叠，仅首次载入；未覆盖的文字使用编辑器默认样式。
/// 文字、选区、输入法和撤销栈沿用 [WinTextEditor]，剪贴板按纯文本读写。
/// 格式与正文分别通过 [WinRichEditBoxState.runs] 和 [WinRichEditBoxState.text] 保存。
class WinRichEditBox extends WinTextEditor {
  const WinRichEditBox({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.style,
    super.caretStyle,
    super.autofocus,
    super.focusNode,
    super.readOnly,
    super.disabled,
    super.scrollController,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.inputFormatters,
    super.inputConfiguration,
    super.maxLength,
    super.tapRegionGroupId,
    super.placeholder,
    super.wordWrap = true,
    super.fixedScrollbars = false,
    this.initialRuns = const [],
    this.onFormattingChanged,
  });

  final List<WinTextRun> initialRuns;

  /// 选区、历史或格式变动后于帧尾通知一次，便于工具栏读取当前格式和撤销状态。
  final VoidCallback? onFormattingChanged;

  @override
  WinRichEditBoxState createState() => WinRichEditBoxState();
}

/// 富文本编辑状态。所有命令使用正文选区；失焦点击工具栏无需重新选择文字。
class WinRichEditBoxState extends _DocumentState {
  @override
  WinRichEditBox get field => widget as WinRichEditBox;

  @override
  String get _defaultFamily => 'Microsoft YaHei UI';

  List<WinTextRun> _runs = const [];
  ({int offset, WinTextFormat format})? _pending;
  bool _queued = false;

  /// 已合并的、不可修改的非默认格式区间。获取快照不复制正文或列表。
  List<WinTextRun> get runs => _runs;

  /// 选区第一个字符的格式；光标处优先返回下一次输入将使用的格式。
  WinTextFormat get currentFormat => selection.isCollapsed ? _insertion(selection.start) : _at(selection.start);

  @override
  void initState() {
    super.initState();
    final content = _Runs();
    var end = 0;
    for (final run in field.initialRuns) {
      if (run.start < end ||
          run.end <= run.start ||
          run.end > buffer.length ||
          _splitsPair(run.start) ||
          _splitsPair(run.end)) {
        throw ArgumentError.value(field.initialRuns, 'initialRuns', '格式必须在正文内、顺序排列且不能重叠或切开代理对');
      }
      content.add(run.start, run.end, run.format);
      end = run.end;
    }
    _runs = content.freeze();
    buffer.captureHistoryState = _snapshot;
    _notify();
  }

  bool _splitsPair(int offset) {
    if (offset <= 0 || offset >= buffer.length) return false;
    final pair = buffer.getText(offset - 1, offset + 1);
    return pair.codeUnitAt(0) & 0xfc00 == 0xd800 && pair.codeUnitAt(1) & 0xfc00 == 0xdc00;
  }

  /// 快照只引用不可变区间。纯格式命令和同组文字输入共用一个历史边界。
  VoidCallback _snapshot() {
    final saved = _runs;
    final pending = _pending;
    return () {
      _runs = saved;
      _pending = pending;
      markSpansChanged();
    };
  }

  /// 第一个与 [offset] 或其后文字相交的区间。查找一行时不遍历前面的格式。
  int _lowerBound(int offset) {
    int lo = 0, hi = _runs.length;
    while (lo < hi) {
      final mid = (lo + hi) >>> 1;
      if (_runs[mid].end <= offset) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  WinTextFormat _at(int offset) {
    final i = _lowerBound(offset);
    return i < _runs.length && _runs[i].start <= offset ? _runs[i].format : const .new();
  }

  WinTextFormat _insertion(int offset) =>
      _pending?.offset == offset ? _pending!.format : _at(offset > 0 ? offset - 1 : 0);

  /// 按字符区间枚举，包含两段显式格式之间的默认正文。
  Iterable<WinTextRun> _pieces(int start, int end) sync* {
    var cursor = start;
    for (var i = _lowerBound(start); i < _runs.length && _runs[i].start < end; i++) {
      final run = _runs[i];
      if (run.start > cursor) yield .new(cursor, run.start, const .new());
      cursor = math.min(end, run.end);
      yield .new(math.max(start, run.start), cursor, run.format);
    }
    if (cursor < end) yield .new(cursor, end, const .new());
  }

  /// 替换格式区间，原地复用完全不受影响的段。删除或插入后移动右侧区间。
  List<WinTextRun> _splice(int start, int end, int delta, void Function(_Runs result) insert) {
    final next = _Runs();
    for (final run in _runs) {
      if (run.start >= start) break;
      next.add(run.start, math.min(start, run.end), run.format, original: run);
    }
    insert(next);
    for (var i = _lowerBound(end); i < _runs.length; i++) {
      final run = _runs[i];
      next.add(math.max(end, run.start) + delta, run.end + delta, run.format, original: run);
    }
    return next.freeze();
  }

  /// 混合选区中有任一处没有此效果就统一开启，否则统一关闭。
  bool toggle(WinTextEffect effect) {
    final range = selection;
    final enabled = range.isCollapsed
        ? currentFormat.has(effect)
        : _pieces(range.start, range.end).every((r) => r.format.has(effect));
    return formatSelection((style) => style.withEffect(effect, !enabled));
  }

  /// 按原格式逐段更新，保留其他样式。无选区时仅决定后续输入，不修改已有文字。
  /// 只读、禁用、组字中或内容没有变化时返回 false。
  bool formatSelection(WinTextFormat Function(WinTextFormat current) change) {
    if (!mounted || readOnly || disabled || isComposing) return false;
    final range = selection;
    if (range.isCollapsed) {
      final before = currentFormat;
      final next = change(before);
      if (before == next) return false;
      buffer.closeHistoryRun();
      _pending = (offset: range.start, format: next);
      _notify();
      return true;
    }
    final start = range.start - (_splitsPair(range.start) ? 1 : 0);
    final end = range.end + (_splitsPair(range.end) ? 1 : 0);
    final next = _splice(start, end, 0, (out) {
      for (final part in _pieces(start, end)) {
        out.add(part.start, part.end, change(part.format));
      }
    });
    if (listEquals(_runs, next)) return false;
    return buffer.changeHistoryState(() {
      _runs = next;
      markSpansChanged();
    });
  }

  /// 去掉选区格式，或让下一次输入恢复默认样式。
  bool clearFormat() => formatSelection((_) => const .new());

  @override
  void replaceDocument(EditableDocument document) {
    _runs = const [];
    _pending = null;
    super.replaceDocument(document);
  }

  @override
  void didReplaceText(EditableEdit edit) {
    super.didReplaceText(edit);
    if (_runs.isEmpty && _pending == null) return;
    final start = edit.start, inserted = edit.inserted.length, removed = edit.removed.length;
    final style = removed > 0 ? _at(start) : _insertion(start);
    _runs = _splice(start, start + removed, inserted - removed, (out) {
      if (inserted > 0) out.add(start, start + inserted, style);
    });
    _pending = null;
    // 跨行增删后，原行号的字符串可能恰好没变。此时也要让排版器比较新旧格式；
    // 同行键入已有正文修订通知，不逐行刷新可见区。
    if (edit.removedLines != 0 || edit.insertedLines != 0) markSpansChanged();
  }

  @override
  void didChangeEditing() {
    if (!selection.isCollapsed || _pending?.offset != selection.start) _pending = null;
    super.didChangeEditing();
    _notify();
  }

  void _notify() {
    if (_queued || !mounted || field.onFormattingChanged == null) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) field.onFormattingChanged?.call();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    final result = super.onKeyEvent(node, event);
    if (result != .ignored || event is KeyUpEvent || isComposing || disabled || readOnly) return result;
    final keys = HardwareKeyboard.instance;
    if (!keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed || keys.isShiftPressed) return .ignored;
    final WinTextEffect? effect = switch (event.logicalKey) {
      .keyB => .bold,
      .keyI => .italic,
      .keyU => .underline,
      _ => null,
    };
    if (effect == null) return .ignored;
    if (event is KeyDownEvent) toggle(effect);
    return .handled;
  }

  @override
  EditableSpanBuilder get spanBuilder => _line;

  @override
  bool get growLineForSpans => true;

  // 只装配实际排版的行。组字下划线叠加到被候选覆盖的片段，不改变已有格式或字符偏移。
  InlineSpan _line({
    required int line,
    required String text,
    required painting.TextStyle style,
    required int start,
    required TextRange composing,
  }) {
    final end = start + text.length;
    final i = _lowerBound(start);
    if (text.isEmpty || (composing.isCollapsed && (i == _runs.length || _runs[i].start >= end))) {
      return TextSpan(text: text, style: style);
    }
    final spans = <TextSpan>[];
    for (final run in _pieces(start, end)) {
      var lo = run.start - start;
      final hi = run.end - start, format = run.format;
      while (lo < hi) {
        final composingHere = lo >= composing.start && lo < composing.end;
        final stop = composingHere
            ? math.min(hi, composing.end)
            : lo < composing.start
            ? math.min(hi, composing.start)
            : hi;
        final underline = composingHere || format.underline;
        spans.add(
          .new(
            text: text.substring(lo, stop),
            style: .new(
              color: format.color,
              fontWeight: format.bold ? .w700 : null,
              fontStyle: format.italic ? .italic : null,
              fontFamily: format.family,
              fontSize: format.size,
              decoration: underline && format.strikeThrough
                  ? _both
                  : underline
                  ? .underline
                  : format.strikeThrough
                  ? .lineThrough
                  : null,
            ),
          ),
        );
        lo = stop;
      }
    }
    return TextSpan(style: style, children: spans);
  }

  static final _both = TextDecoration.combine(const [.underline, .lineThrough]);
}

/// 规范化时跳过默认格式、合并相邻同类项。结果只读，撤销栈与外部调用者可安全共享。
class _Runs {
  final _items = <WinTextRun>[];

  void add(int start, int end, WinTextFormat format, {WinTextRun? original}) {
    if (start >= end || format == const WinTextFormat()) return;
    if (_items.isNotEmpty && _items.last.end == start && _items.last.format == format) {
      _items.last = .new(_items.last.start, end, format);
    } else if (original != null && original.start == start && original.end == end) {
      _items.add(original);
    } else {
      _items.add(.new(start, end, format));
    }
  }

  List<WinTextRun> freeze() => _items.isEmpty ? const [] : .unmodifiable(_items);
}
