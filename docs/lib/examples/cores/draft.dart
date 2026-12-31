import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import 'start.dart' show CoreExample;

/// Draft history.
@Preview(name: 'Draft history', group: 'Editable', size: .new(640, 332))
Widget editDraft() => const CoreExample(child: DraftExample());

/// Keep the draft and its history when switching to read-only mode.
class const DraftExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<EditableState>.new);
    final readOnly = useState(false);

    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          DraftToolbar(editor: editor, readOnly: readOnly.value),
          Editable(
            key: editor,
            initialText: 'Picnic at the park.\nBring a camera.',
            placeholder: 'Write a note…',
            minLine: 3,
            maxLine: 4,
            readOnly: readOnly.value,
            retainSelectionOnBlur: true,
            selectionRadius: 4,
            style: .new(
              padding: const .all(12),
              borderRadius: .circular(10),
              border: const .all(borderColor: .new(0xff73b5aa)),
            ),
          ),
          Button(
            onTap: (_) => readOnly.value = !readOnly.value,
            child: readOnly.value ? 'Edit' : 'Read only',
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Keep selection available when the writing commands are disabled.
class const DraftToolbar({
  super.key,
  required final GlobalKey<EditableState> editor,
  required final bool readOnly,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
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
  );
}
// #endregion implementation
