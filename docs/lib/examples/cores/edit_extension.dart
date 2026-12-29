import 'package:core_widgets/cores.dart'
    show
        Div,
        Editable,
        EditableState,
        EditableDocument,
        EditableSpanBuilder,
        EditableEdit,
        FlatDocument;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show CaretStyle;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Extend Editable with document commands.
@Preview(
  name: 'Extend Editable with document commands',
  group: 'Editable',
  size: .new(640, 424),
)
Widget editExtension() => const CoreExample(child: _Extension());

class _Extension extends HookWidget {
  const _Extension();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<_NoteState>.new);
    final log = useState('The first line starts selected');
    return DemoPanel(
      commands: {
        'Accent': () => editor.currentState!.toggleAccent(),
        'Focus': () => editor.currentState!.focusText(),
        'New note': () {
          editor.currentState!.open('Next draft\nNo undo across notes');
          log.value = 'New document · no undo';
        },
        'Undo': () => editor.currentState!.undo(),
      },
      status: log.value,
      child: _Note(
        key: editor,
        initialText: 'Heading\nWrite a note',
        onEdit: (edit) {
          log.value =
              'Line ${edit.line + 1} at ${edit.start}: −${edit.removed.length} +${edit.inserted.length}\nBreaks: −${edit.removedLines} +${edit.insertedLines}';
        },
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Add a small public contract without exposing the protected edit buffer.
class _Note extends Editable {
  const _Note({super.key, required super.initialText, required this.onEdit})
    : super(
        minLine: 3,
        maxLine: 4,
        retainSelectionOnBlur: true,
        style: const .new(padding: .all(10), bgColor: .new(0xfff1f4fc)),
      );

  final ValueChanged<EditableEdit> onEdit;

  @override
  _NoteState createState() => _NoteState();
}

class _NoteState extends EditableState<_Note> {
  bool _accent = true;

  @override
  CaretStyle get defaultCaretStyle =>
      const .new(color: .new(0xff6251cf), showInSelection: true, blink: .none);

  @override
  bool get growLineForSpans => true;

  @override
  EditableDocument createDocument() => FlatDocument(widget.initialText);

  @override
  TextSelection initialSelection(EditableDocument document) =>
      .new(baseOffset: 0, extentOffset: document.lineRange(0).end);

  @override
  void didReplaceText(EditableEdit edit) => widget.onEdit(edit);

  @override
  EditableSpanBuilder get spanBuilder =>
      ({
        required line,
        required text,
        required style,
        required start,
        required composing,
      }) => TextSpan(
        text: text,
        style: line == 0 && _accent
            ? style.copyWith(
                color: const .new(0xff6251cf),
                fontWeight: .w700,
                fontSize: 19,
              )
            : style,
      );

  /// Invalidate styled runs without adding a text edit to history.
  void toggleAccent() {
    _accent = !_accent;
    markSpansChanged();
  }

  void focusText() => requestEditorFocus();

  void open(String text) => replaceDocument(FlatDocument(text));

  /// Show the proposed IME window, not a second editable copy of the document.
  @override
  Widget buildContent(BuildContext context, Widget editable) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      editable,
      ValueListenableBuilder(
        valueListenable: editingValue,
        builder: (_, value, _) {
          final window = imeWindow();
          return Div(
            style: const .new(
              padding: .all(6),
              fontSize: 12,
              color: .new(0xff4c5684),
            ),
            child: focused
                ? 'IME [${window.start}, ${window.end})'
                : '${buffer.lineCount} lines · ${value.text.length} units',
          );
        },
      ),
    ],
  );
}
// #endregion implementation
