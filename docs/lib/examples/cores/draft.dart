import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep the draft and its history when switching to read-only mode.
class const DraftExample({super.key}) extends StatefulWidget {
  @override
  State<DraftExample> createState() => _DraftState();
}

class _DraftState extends State<DraftExample> {
  final editor = GlobalKey<EditableState>();
  bool readOnly = false;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 420,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          alignment: .center,
          runSpacing: 8,
          spacing: 6,
          children: [
            for (final action in ['All', 'Add', 'Clear', 'Undo', 'Redo'])
              Button(
                disabled: readOnly && action != 'All',
                style: .new(
                  padding: const .all(8),
                  borderRadius: .circular(6),
                  bgColor: const .new(0xffe5f6f1),
                  color: const .new(0xff075b50),
                  onTap: const .new(opacity: .65),
                  onDisabled: const .new(opacity: .4),
                ),
                onTap: (_) {
                  final state = editor.currentState!;
                  switch (action) {
                    case 'All':
                      state.selectAll();
                    case 'Add':
                      state.insertText('See you Saturday!');
                    case 'Clear':
                      state.clear();
                    case 'Undo':
                      state.undo();
                    case 'Redo':
                      state.redo();
                  }
                },
                child: action,
              ),
          ],
        ),
        Editable(
          key: editor,
          initialText: 'Picnic at the park.\nBring a camera.',
          placeholder: 'Write a note…',
          minLine: 3,
          maxLine: 4,
          readOnly: readOnly,
          retainSelectionOnBlur: true,
          selectionRadius: 4,
          style: .new(
            padding: const .all(12),
            borderRadius: .circular(10),
            border: const .all(borderColor: .new(0xff73b5aa)),
          ),
        ),
        Button(
          onTap: (_) => setState(() => readOnly = !readOnly),
          child: readOnly ? 'Edit' : 'Read only',
        ),
      ],
    ),
  );
}
