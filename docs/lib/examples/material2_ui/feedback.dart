import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useRef, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Messages and undo.
@Preview(name: 'Messages and undo', group: 'Material 2', size: .new(640, 314))
Widget m2Feedback() => const M2StartExample(child: M2FeedbackExample());

/// Compare a toast and an undoable message.
class M2FeedbackExample extends HookWidget {
  const M2FeedbackExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region archive
    final archived = useState(false);
    final notice = useRef<NoticeController?>(null);
    useEffect(
      () => () {
        notice.value?.close();
      },
      [notice],
    );

    void archive() {
      archived.value = true;
      notice.value = M2Message.show(
        context,
        UndoMessage(
          onUndo: () {
            notice.value?.close();
            if (context.mounted) archived.value = false;
          },
        ),
        duration: .zero,
      );
    }
    // #endregion archive

    // #region usage
    return Wrap(
      spacing: 12,
      crossAxisAlignment: .center,
      children: [
        M2Tooltip(
          message: 'Save changes',
          child: M2Button(
            variant: .outline,
            child: 'Save',
            onTap: (_) => M2Toast.show(context, 'Saved'),
          ),
        ),
        M2Button(
          type: .primary,
          disabled: archived.value,
          child: archived.value ? 'Archived' : 'Archive',
          onTap: (_) => archive(),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Add an undo action to a persistent message.
class const UndoMessage({super.key, required final VoidCallback onUndo})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    children: [
      const Text('Archived'),
      M2Button(variant: .text, child: 'Undo', onTap: (_) => onUndo()),
    ],
  );
}
// #endregion implementation
