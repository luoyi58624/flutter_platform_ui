import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useRef, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Messages and undo.
@Preview(name: 'Messages and undo', group: 'Material 2', size: .new(640, 314))
Widget m2Feedback() =>
    const AndroidStartExample(child: AndroidFeedbackExample());

/// Compare a toast and an undoable message.
class AndroidFeedbackExample extends HookWidget {
  const AndroidFeedbackExample({super.key});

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
      notice.value = AndroidMessage.show(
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
        AndroidTooltip(
          message: 'Save changes',
          child: AndroidButton(
            variant: .outline,
            child: 'Save',
            onTap: (_) => AndroidToast.show(context, 'Saved'),
          ),
        ),
        AndroidButton(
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
      AndroidButton(variant: .text, child: 'Undo', onTap: (_) => onUndo()),
    ],
  );
}
// #endregion implementation
