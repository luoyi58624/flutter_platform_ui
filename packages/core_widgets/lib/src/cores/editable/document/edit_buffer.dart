import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'document.dart';

/// 一次文本替换，偏移按替换前的文档计算。
@immutable
final class EditableEdit {
  /// 创建替换描述。
  const EditableEdit({
    required this.start,
    required this.removed,
    required this.inserted,
    required this.line,
    required this.removedLines,
    required this.insertedLines,
  });

  /// 替换起点。
  final int start;

  /// 被删除的文字。
  final String removed;

  /// 插入的文字。
  final String inserted;

  /// 起点所在的逻辑行。
  final int line;

  /// 删除的换行符数量。
  final int removedLines;

  /// 插入的换行符数量。
  final int insertedLines;
}

/// 编辑引擎：持有文档、选区与组字范围，执行输入规则并维护撤销历史。
///
/// 编辑器 State 持有它，内核各部分都从这里读写正文；对外只经 State 的公开操作暴露。
/// 只有 `\n` 被视为换行。
final class EditBuffer extends ChangeNotifier implements ValueListenable<TextEditingValue> {
  /// 以 [document] 为初始正文；未给出 [selection] 时光标位于文末。
  EditBuffer(EditableDocument document, {TextSelection? selection})
    : _document = document,
      _selection = _clamp(selection ?? TextSelection.collapsed(offset: document.length), document.length);

  EditableDocument _document;
  TextSelection _selection;
  TextRange _composing = TextRange.empty;
  int _docRevision = 0;
  bool _singleLine = false;
  int? _maxLength;
  List<TextInputFormatter> _inputFormatters = const [];
  final _textChanges = _Notifier();
  bool _disposed = false;

  final _undo = <_Edit>[];
  final _redo = <_Edit>[];
  bool _runOpen = false;
  _Edit? _draft;

  /// 正文替换后、通知监听者之前调用，此时文档、选区与组字范围都已更新。
  ///
  /// 大文本编辑器据此通知高亮插件和编辑回调；[reset] 不触发。
  ValueChanged<EditableEdit>? onReplaced;

  /// 可选的历史附属状态，例如富文本的格式区间。每个输入分组只在开始时取一次快照。
  ///
  /// 返回一个同步恢复回调，建议只捕获不可变快照的引用。回放时正文和选区先恢复，
  /// 然后执行 [onReplaced] 和此回调，最后通知监听者。回调不能再次编辑正文。
  /// 在首笔编辑前设置，普通纯文本输入不需要设置，也不会创建快照。
  VoidCallback Function()? captureHistoryState;

  /// 当前文档。
  EditableDocument get document => _document;

  /// 当前全文；大文本按需使用 [getText] 读取片段。
  String get text => _document.text;

  /// 正文的 UTF-16 长度。
  int get length => _document.length;

  /// 当前选区，折叠选区就是光标。
  TextSelection get selection => _selection;

  /// 当前输入法组合范围，没有组合时为 [TextRange.empty]。
  TextRange get composing => _composing;

  /// 文本、选区和组合范围的官方值对象，供格式化与平台输入使用。
  @override
  TextEditingValue get value => TextEditingValue(text: _document.text, selection: _selection, composing: _composing);

  /// 输入法是否仍有尚未结束的组合会话。
  bool get hasActiveImeComposition => _composing.isValid && !_composing.isCollapsed;

  /// 已确认的文本长度，不包含当前组合候选。
  int get committedTextLength => hasActiveImeComposition ? length - (_composing.end - _composing.start) : length;

  /// 是否限制为单行输入。
  bool get singleLine => _singleLine;

  /// 后续输入允许的最大长度，按 UTF-16 计。
  int? get maxLength => _maxLength;

  /// 输入格式化规则，只作用于用户输入。
  List<TextInputFormatter> get inputFormatters => _inputFormatters;

  /// 原地更新后续输入规则，保留正文和选区。
  void configure({
    required bool singleLine,
    required int? maxLength,
    List<TextInputFormatter> inputFormatters = const [],
  }) {
    _singleLine = singleLine;
    _maxLength = maxLength;
    _inputFormatters = inputFormatters;
  }

  /// 只读取指定范围的正文。
  String getText(int start, int end) => _document.slice(start, end);

  /// 当前选中的正文。
  String get selectedText => _document.slice(_selection.start, _selection.end);

  /// 逻辑行数，空文本也保留一行。
  int get lineCount => _document.lineCount;

  /// 返回逻辑行的正文范围，不含换行符。
  TextRange lineRange(int line) => _document.lineRange(line);

  /// 读取一行正文，不包含行尾换行符。
  String lineText(int line) => _document.lineText(line);

  /// 返回指定偏移所在的逻辑行。
  int lineAtOffset(int offset) => _document.lineAtOffset(offset);

  /// 只在文本改变时通知。
  Listenable get textChanges => _textChanges;

  /// 文本修订号，用于丢弃过期的排版和定位结果。
  int get docRevision => _docRevision;

  /// 换一份文档：清空撤销历史与组字，光标回到开头。用于编辑器换 `src`，不触发 [onReplaced]。
  void reset(EditableDocument document) {
    _document = document;
    _draft = null;
    _undo.clear();
    _redo.clear();
    _runOpen = false;
    _selection = const TextSelection.collapsed(offset: 0);
    _composing = TextRange.empty;
    _docRevision++;
    _textChanges.notify();
    notifyListeners();
  }

  /// 程序性替换指定范围，不经过输入规则；缺省把光标移到插入内容之后。
  ///
  /// [addToHistory] 为 false 时这次修改不可撤销，已有历史随之清空，避免旧记录的坐标失效。
  void replaceRange(
    int start,
    int end,
    String text, {
    TextSelection? selection,
    TextRange composing = TextRange.empty,
    bool addToHistory = true,
  }) {
    _replace(start, end, text, selection: selection, composing: composing, history: addToHistory ? .record : .clear);
    _runOpen = false;
  }

  /// 按用户输入处理文字：依次应用单行、长度上限和格式化规则，缺省替换当前选区。
  void insertText(String text, {TextRange? range, TextSelection? selection}) =>
      _input(range?.start ?? _selection.start, range?.end ?? _selection.end, text, selection: selection);

  /// 平台输入法与键盘产生的修改，经过输入规则并参与撤销分组。
  void applyInput(int start, int end, String text, {TextSelection? selection, TextRange composing = TextRange.empty}) =>
      _input(start, end, text, selection: selection, composing: composing);

  /// 更新选区，默认结束当前组合输入。
  void setSelection(TextSelection selection, {bool keepComposing = false}) {
    final next = _clamp(selection, length);
    final composing = keepComposing ? _composing : TextRange.empty;
    if (!keepComposing && hasActiveImeComposition) return _endComposing(next);
    if (next == _selection && composing == _composing) return;
    _selection = next;
    _composing = composing;
    _runOpen = false;
    notifyListeners();
  }

  /// 文本范围不变时同步鼠标命中位置的亲和性。
  ///
  /// TextSelection 的等值比较忽略非折叠范围的亲和性，桌面鼠标越过折行仍要更新视觉光标。
  bool syncMouseCaretAffinity(TextSelection selection) {
    if (_disposed || _selection != selection || _selection.affinity == selection.affinity) return false;
    _selection = selection;
    notifyListeners();
    return true;
  }

  /// 选中全部正文。
  void selectAll() => setSelection(TextSelection(baseOffset: 0, extentOffset: length));

  /// 结束当前输入法组合。取消时恢复组字前的文字和选区，包括被候选覆盖的原文。
  bool finishImeComposition({bool commit = true}) {
    if (!hasActiveImeComposition) return false;
    if (commit) {
      _endComposing(_selection);
    } else {
      final draft = _draft!;
      _draft = null;
      _runOpen = false;
      _replace(
        draft.start,
        draft.start + draft.inserted.length,
        draft.removed,
        selection: draft.before,
        history: .skip,
        restore: draft.restore,
      );
    }
    return true;
  }

  /// 组字时先撤销本轮候选，不消耗已确认的历史。
  bool get canUndo => hasActiveImeComposition || _undo.isNotEmpty;

  /// 重做记录基于已确认的正文，预编辑期间暂不可用。
  bool get canRedo => !hasActiveImeComposition && _redo.isNotEmpty;

  /// 结束连续输入的撤销分组，之后的输入另起一步。
  void closeHistoryRun() => _runOpen = false;

  /// 将不改变文字的操作（如加粗选区）与输入放入同一撤销栈，切断前后的连续输入。
  /// [change] 只应同步修改附属状态。未注册快照、组字中或已销毁时什么也不做，返回 false。
  bool changeHistoryState(VoidCallback change) {
    final capture = captureHistoryState;
    if (_disposed || capture == null || hasActiveImeComposition) return false;
    final record = _Edit(_selection.start, '', '', _selection, _selection, capture());
    change();
    _runOpen = false;
    _push(record);
    notifyListeners();
    return true;
  }

  /// 可撤销的步数，仅供测试断言撤销分组。
  int get undoDepth => _undo.length;

  /// 可重做的步数，仅供测试断言撤销分组。
  int get redoDepth => _redo.length;

  /// 撤销最近一次编辑。
  bool undo() {
    if (hasActiveImeComposition) return finishImeComposition(commit: false);
    if (_undo.isEmpty) return false;
    final edit = _undo.removeLast();
    _redo.add(edit);
    _runOpen = false;
    _replay(edit, undo: true);
    return true;
  }

  /// 重做最近一次撤销。
  bool redo() {
    if (!canRedo) return false;
    final edit = _redo.removeLast();
    _undo.add(edit);
    _runOpen = false;
    _replay(edit, undo: false);
    return true;
  }

  // 栈间移动时交换方向，单条记录始终只持有一个快照。
  void _replay(_Edit edit, {required bool undo}) {
    final restore = edit.restore;
    if (restore != null) edit.restore = captureHistoryState?.call();
    _replace(
      edit.start,
      edit.start + (undo ? edit.inserted : edit.removed).length,
      undo ? edit.removed : edit.inserted,
      selection: undo ? edit.before : edit.after,
      history: .skip,
      restore: restore,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    onReplaced = null;
    captureHistoryState = null;
    _draft = null;
    _undo.clear();
    _redo.clear();
    _textChanges.dispose();
    super.dispose();
  }

  // 用户输入：组合期间原样交给输入法呈现，组合结束的那次修改再统一执行规则，
  // 否则 digitsOnly 一类过滤器会把拼音候选提前删掉。
  void _input(int start, int end, String text, {TextSelection? selection, TextRange composing = TextRange.empty}) {
    start = start.clamp(0, length);
    end = end.clamp(start, length);
    final raw = text;
    text = _singleLine ? text.replaceAll(_lineBreaks, '') : text.replaceAll(_carriageReturns, '\n');
    final active = composing.isValid && !composing.isCollapsed;
    // 文字被改写后，调用方按原文算出的选区不再可靠，回落到插入内容之后。
    var explicit = text.length == raw.length ? selection : null;
    if (!active) {
      final limit = _maxLength;
      if (limit != null) {
        // 平台可能只发候选最后一个字的差量。超长时把未受限的候选前后缀也纳入裁剪，
        // 保留这次输入之外的原文；普通输入不读取额外片段。
        final draft = _draft;
        if (draft != null && length - (end - start) + text.length > limit) {
          final low = math.min(start, draft.start);
          final high = math.max(end, draft.start + draft.inserted.length);
          if (low < start) text = _document.slice(low, start) + text;
          if (high > end) text += _document.slice(end, high);
          start = low;
          end = high;
        }
        final room = math.max(0, limit - (length - (end - start)));
        if (text.length > room) {
          // 不把代理对截成半个字符。
          final cut = room > 0 && _isHighSurrogate(text.codeUnitAt(room - 1)) ? room - 1 : room;
          text = text.substring(0, cut);
          explicit = null;
        }
      }
      if (_inputFormatters.isNotEmpty) {
        final current = _document.text;
        // 拒绝编辑的 formatter 会原样返回 old。不能把拼音或删掉原选区的正文当成旧值。
        final draft = _draft;
        final old = draft == null
            ? TextEditingValue(text: current, selection: _selection)
            : TextEditingValue(
                text: current.replaceRange(draft.start, draft.start + draft.inserted.length, draft.removed),
                selection: draft.before,
              );
        final proposed = TextEditingValue(
          text: current.replaceRange(start, end, text),
          selection: _clamp(
            explicit ?? TextSelection.collapsed(offset: start + text.length),
            length - (end - start) + text.length,
          ),
        );
        var formatted = proposed;
        for (final formatter in _inputFormatters) {
          formatted = formatter.formatEditUpdate(old, formatted);
        }
        if (formatted.text != proposed.text || formatted.selection != proposed.selection) {
          final diff = editableDiff(current, formatted.text);
          start = diff.start;
          end = diff.end;
          text = diff.text;
          explicit = formatted.selection;
        }
      }
    }
    final wasComposing = hasActiveImeComposition;
    _replace(start, end, text, selection: explicit, composing: composing, history: .merge);
    // 英文按空白分词成组，输入法每次上屏单独成组。
    if (!active && (wasComposing || text.isNotEmpty && _whitespace.hasMatch(text[text.length - 1]))) _runOpen = false;
  }

  // 组合不带文本修改地结束时，把候选文字补走一遍输入规则。
  void _endComposing(TextSelection selection) {
    final range = _composing;
    _input(range.start, range.end, _document.slice(range.start, range.end), selection: selection);
  }

  void _replace(
    int start,
    int end,
    String inserted, {
    TextSelection? selection,
    TextRange composing = TextRange.empty,
    required _History history,
    VoidCallback? restore,
  }) {
    start = start.clamp(0, length);
    end = end.clamp(start, length);
    final removed = _document.slice(start, end);
    final nextLength = length - removed.length + inserted.length;
    final after = _clamp(selection ?? TextSelection.collapsed(offset: start + inserted.length), nextLength);
    final textChanged = removed != inserted;
    var first = 0, removedLines = 0, insertedLines = 0;
    if (textChanged) {
      switch (history) {
        case .record || .merge:
          restore = _record(
            start,
            end,
            removed,
            inserted,
            after,
            merge: history == .merge,
            composing: composing.isValid && !composing.isCollapsed,
          );
        case .clear:
          _draft = null;
          _undo.clear();
          _redo.clear();
        case .skip:
          break;
      }
      first = lineAtOffset(start);
      final last = lineAtOffset(end);
      insertedLines = _document.replace(start, end, inserted, firstLine: first, lastLine: last);
      removedLines = last - first;
      _docRevision++;
    }
    final next = composing.isValid && !composing.isCollapsed && composing.end <= nextLength
        ? composing
        : TextRange.empty;
    if (next.isCollapsed) {
      _draft?.after = after;
      final cancelled = _commitDraft();
      restore ??= cancelled;
    } else {
      // 输入法可能先标记已有文字再改写。即便首帧没有文字差量，也要保存最初的选区。
      _draft ??= _Edit(next.start, '', '', _selection, after, captureHistoryState?.call());
      _runOpen = false;
    }
    if (!textChanged && restore == null && after == _selection && next == _composing) return;
    _selection = after;
    _composing = next;
    if (textChanged) {
      onReplaced?.call(
        EditableEdit(
          start: start,
          removed: removed,
          inserted: inserted,
          line: first,
          removedLines: removedLines,
          insertedLines: insertedLines,
        ),
      );
    }
    restore?.call();
    if (textChanged) _textChanges.notify();
    notifyListeners();
  }

  // 与上一步相接的连续输入并入同一条记录：覆盖范围取并集，旧文字和新文字各自拼接。
  // 组合期间新开的记录先留在 [_draft]，候选中间态不进入历史，组合结束时才转正。
  VoidCallback? _record(
    int start,
    int end,
    String removed,
    String inserted,
    TextSelection after, {
    required bool merge,
    required bool composing,
  }) {
    // 首次候选不能粘到上次输入；等确认后才使原有的重做分支失效。
    final last = _draft ?? (merge && !composing && _runOpen && _undo.isNotEmpty ? _undo.last : null);
    final lastEnd = last == null ? 0 : last.start + last.inserted.length;
    if (last != null && (_draft != null && merge || start <= lastEnd && end >= last.start)) {
      final low = math.min(start, last.start), high = math.max(end, lastEnd);
      final mergedRemoved = _document.slice(low, last.start) + last.removed + _document.slice(lastEnd, high);
      final mergedInserted = _document.slice(low, start) + inserted + _document.slice(end, high);
      last
        ..start = low
        ..removed = mergedRemoved
        ..inserted = mergedInserted
        ..after = after;
      // 候选中途可能变回原文，等确认时再判定是否抵消，避免丢掉原选区。
      if (_draft == null && mergedRemoved == mergedInserted) return _undo.removeLast().restore;
      return null;
    }
    _commitDraft()?.call();
    final edit = _Edit(start, removed, inserted, _selection, after, captureHistoryState?.call());
    if (composing) {
      _draft = edit;
    } else {
      _push(edit);
    }
    _runOpen = merge;
    return null;
  }

  void _push(_Edit edit) {
    _redo.clear();
    _undo.add(edit);
    if (_undo.length > _historyLimit) _undo.removeAt(0);
  }

  VoidCallback? _commitDraft() {
    final draft = _draft;
    if (draft == null) return null;
    _draft = null;
    if (draft.removed == draft.inserted) return draft.restore;
    _push(draft);
    return null;
  }

  static const _historyLimit = 200;
  static final _lineBreaks = RegExp(r'[\r\n]+');
  static final _carriageReturns = RegExp(r'\r\n?');
  static final _whitespace = RegExp(r'\s');

  static bool _isHighSurrogate(int unit) => unit & 0xFC00 == 0xD800;

  static TextSelection _clamp(TextSelection selection, int length) {
    if (!selection.isValid) return TextSelection.collapsed(offset: length);
    final base = selection.baseOffset.clamp(0, length), extent = selection.extentOffset.clamp(0, length);
    if (base == selection.baseOffset && extent == selection.extentOffset) return selection;
    return selection.copyWith(baseOffset: base, extentOffset: extent);
  }
}

/// 按公共前后缀求出把 [from] 变成 [to] 的最小替换。
({int start, int end, String text}) editableDiff(String from, String to) {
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

enum _History { record, merge, clear, skip }

final class _Edit {
  _Edit(this.start, this.removed, this.inserted, this.before, this.after, this.restore);
  VoidCallback? restore;
  int start;
  String removed;
  String inserted;
  final TextSelection before;
  TextSelection after;
}

final class _Notifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
