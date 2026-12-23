import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/editable/document/document.dart' show EditableDocument;
import 'package:base_ui/src/cores/editable/document/edit_buffer.dart' show EditBuffer;
import 'package:flutter/foundation.dart' show ValueListenable;

class EditingStyle {
  const EditingStyle({
    this.viewStyle,
    this.placeholderStyle,
    this.caretStyle,
    this.softWrap = true,
    this.cacheExtent = 500,
    this.scrollController,
    this.horizontalScrollController,
    this.spanBuilder,
  });

  final ElStyle? viewStyle;
  final ElStyle? placeholderStyle;
  final ElCaretStyle? caretStyle;
  final bool softWrap;
  final double cacheExtent;
  final ScrollController? scrollController;
  final ScrollController? horizontalScrollController;
  final EditableSpanBuilder? spanBuilder;
}

/// 文档编辑器从起点开始，输入框按内核默认值从末尾开始。
class CoreEditor extends ElEditableView {
  const CoreEditor({
    super.key,
    required super.initialText,
    super.focusNode,
    super.placeholder,
    super.readOnly,
    super.retainSelectionOnBlur,
    super.viewStyle,
    super.placeholderStyle,
    super.caretStyle,
    super.softWrap,
    super.verticalScrollController,
    super.horizontalScrollController,
    super.scrollbars,
    super.selectionExtendToLineEnd,
    super.selectionHandleColor,
    super.selectionRadius,
    super.enabledMagnifier,
    super.enabledSelectionToolbar,
    super.enabledSelectionHandles,
  });
  @override
  ElEditableViewState createState() => _EditorState();
}

class _EditorState extends ElEditableViewState<CoreEditor> {
  @override
  TextSelection initialSelection(EditableDocument document) => const TextSelection.collapsed(offset: 0);
  @override
  ElCaretStyle get defaultCaretStyle => const ElCaretStyle(showInSelection: true);
}

class EditorProbe {
  EditorProbe({String text = '', this.singleLine = false, this.scrollController, this.horizontalScrollController})
    : _initial = text;
  final String _initial;
  final bool singleLine;
  final ScrollController? scrollController, horizontalScrollController;
  final key = GlobalKey<ElEditableViewState>();
  EditBuffer? _lastBuffer;
  ElEditableViewState? get maybeState => key.currentState;
  ElEditableViewState get state => key.currentState!;
  EditBuffer get buffer => maybeState == null ? _lastBuffer! : (_lastBuffer = state.debugBuffer);

  Widget editor({
    FocusNode? focusNode,
    String? placeholder,
    bool readOnly = false,
    bool retainSelectionOnBlur = false,
    EditingStyle style = const EditingStyle(),
    bool softWrap = true,
    bool scrollbars = true,
    bool selectionExtendToLineEnd = false,
    double? selectionRadius,
    Color? selectionHandleColor,
    bool enabledSelectionHandles = true,
    bool enabledMagnifier = true,
    bool enabledSelectionToolbar = true,
  }) {
    if (singleLine) {
      return editableText(
        focusNode: focusNode,
        readOnly: readOnly,
        style: style,
        retainSelectionOnBlur: retainSelectionOnBlur,
        enabledSelectionHandles: enabledSelectionHandles,
        enabledSelectionToolbar: enabledSelectionToolbar,
        enabledMagnifier: enabledMagnifier,
      );
    }
    return CoreEditor(
      key: key,
      initialText: _initial,
      focusNode: focusNode,
      placeholder: placeholder,
      readOnly: readOnly,
      retainSelectionOnBlur: retainSelectionOnBlur,
      viewStyle: style.viewStyle,
      placeholderStyle: style.placeholderStyle,
      caretStyle: style.caretStyle,
      softWrap: softWrap,
      verticalScrollController: scrollController,
      horizontalScrollController: horizontalScrollController,
      scrollbars: scrollbars,
      selectionExtendToLineEnd: selectionExtendToLineEnd,
      selectionHandleColor: selectionHandleColor,
      selectionRadius: selectionRadius ?? 0,
      enabledSelectionHandles: enabledSelectionHandles,
      enabledSelectionToolbar: enabledSelectionToolbar,
      enabledMagnifier: enabledMagnifier,
    );
  }

  Widget editableText({
    FocusNode? focusNode,
    bool readOnly = false,
    bool retainSelectionOnBlur = false,
    EditingStyle style = const EditingStyle(),
    int minLine = 1,
    int? maxLine,
    bool obscureText = false,
    bool selectionExtendToLineEnd = false,
    Color? selectionHandleColor,
    bool enabledSelectionHandles = true,
    bool enabledMagnifier = true,
    bool enabledSelectionToolbar = true,
  }) => ElEditableView(
    key: key,
    initialText: _initial,
    focusNode: focusNode,
    readOnly: readOnly,
    retainSelectionOnBlur: retainSelectionOnBlur,
    viewStyle: style.viewStyle,
    placeholderStyle: style.placeholderStyle,
    caretStyle: style.caretStyle,
    minLine: minLine,
    maxLine: singleLine || obscureText ? 1 : maxLine,
    verticalScrollController: scrollController,
    horizontalScrollController: horizontalScrollController,
    obscuringCharacter: obscureText ? '•' : null,
    selectionExtendToLineEnd: selectionExtendToLineEnd,
    selectionHandleColor: selectionHandleColor,
    enabledSelectionHandles: enabledSelectionHandles,
    enabledSelectionToolbar: enabledSelectionToolbar,
    enabledMagnifier: enabledMagnifier,
  );
  bool get hasView => maybeState?.mounted ?? false;

  /// 是否挂载的是自由布局的编辑内核宿主。
  bool get isEditor => key.currentState is _EditorState;

  // --- 读取 -------------------------------------------------------------

  String get text => maybeState == null && _lastBuffer == null ? _initial : buffer.text;
  set text(String value) => replaceRange(0, length, value, selection: _clamp(selection, value.length));
  int get length => maybeState == null && _lastBuffer == null ? _initial.length : buffer.length;
  TextSelection get selection => buffer.selection;
  TextRange get composing => buffer.composing;
  TextEditingValue get value => buffer.value;
  bool get hasActiveImeComposition => buffer.hasActiveImeComposition;
  int get committedTextLength => buffer.committedTextLength;
  String getText(int start, int end) => buffer.getText(start, end);
  String get selectedText => buffer.selectedText;
  int get lineCount => buffer.lineCount;
  TextRange lineRange(int line) => buffer.lineRange(line);
  String lineText(int line) => buffer.lineText(line);
  int lineAtOffset(int offset) => buffer.lineAtOffset(offset);
  Listenable get textChanges => buffer.textChanges;
  int get docRevision => buffer.docRevision;
  bool get canUndo => buffer.canUndo;
  bool get canRedo => buffer.canRedo;
  int get undoDepth => buffer.undoDepth;
  int get redoDepth => buffer.redoDepth;

  void addListener(VoidCallback listener) => buffer.addListener(listener);
  void removeListener(VoidCallback listener) => buffer.removeListener(listener);

  // --- 修改 -------------------------------------------------------------

  void replaceRange(
    int start,
    int end,
    String text, {
    TextSelection? selection,
    TextRange composing = TextRange.empty,
    bool addToHistory = true,
  }) => buffer.replaceRange(start, end, text, selection: selection, composing: composing, addToHistory: addToHistory);
  void deleteRange(int start, int end) => replaceRange(start, end, '');
  void clear() => replaceRange(0, length, '', selection: const TextSelection.collapsed(offset: 0));
  void insertText(String text, {TextRange? range, TextSelection? selection}) =>
      buffer.insertText(text, range: range, selection: selection);
  void applyInput(int start, int end, String text, {TextSelection? selection, TextRange composing = TextRange.empty}) =>
      buffer.applyInput(start, end, text, selection: selection, composing: composing);
  void setSelection(TextSelection selection, {bool keepComposing = false}) =>
      buffer.setSelection(selection, keepComposing: keepComposing);
  void collapseTo(int offset) => setSelection(TextSelection.collapsed(offset: offset));
  void selectAll() => buffer.selectAll();
  bool finishImeComposition({bool commit = true}) => buffer.finishImeComposition(commit: commit);
  void closeHistoryRun() => buffer.closeHistoryRun();
  bool undoEdit() => buffer.undo();
  bool redoEdit() => buffer.redo();

  // --- 几何 -------------------------------------------------------------

  ValueListenable<Rect?> get caretGeometry => state.caretGeometry;
  TextPosition positionAtGlobal(Offset position) =>
      maybeState?.positionAtGlobal(position) ?? TextPosition(offset: selection.extentOffset);
  Rect? rectAtOffset(int offset, {TextAffinity affinity = TextAffinity.downstream}) =>
      maybeState?.rectAtOffset(offset, affinity: affinity);
  Rect? caretRectInEditor() => rectAtOffset(selection.extentOffset, affinity: selection.affinity);
  Rect? caretRectGlobal() =>
      maybeState?.rectAtOffset(selection.extentOffset, affinity: selection.affinity, global: true);
  List<Rect> rectsForRangeInEditor(TextRange range) => maybeState?.rectsForRange(range) ?? const [];
  List<Rect> rectsForRangeGlobal(TextRange range) => maybeState?.rectsForRange(range, global: true) ?? const [];
  Future<bool> revealCaret() => maybeState?.revealCaret() ?? Future.value(false);

  /// 编辑器随组件卸载释放，探针本身没有需要释放的资源。
  void dispose() {}

  static TextSelection _clamp(TextSelection selection, int length) {
    if (!selection.isValid) return TextSelection.collapsed(offset: length);
    return selection.copyWith(
      baseOffset: selection.baseOffset.clamp(0, length),
      extentOffset: selection.extentOffset.clamp(0, length),
    );
  }
}
