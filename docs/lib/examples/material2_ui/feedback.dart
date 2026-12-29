import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useRef, useState;
import 'package:material2_ui/material2_ui.dart';

/// Compare a toast and an undoable message.
class M2FeedbackExample extends HookWidget {
  const M2FeedbackExample({super.key});

  @override
  Widget build(BuildContext context) {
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
        Row(
          mainAxisSize: .min,
          children: [
            const Text('Archived'),
            M2Button(
              variant: .text,
              child: 'Undo',
              onTap: (_) {
                notice.value?.close();
                if (context.mounted) archived.value = false;
              },
            ),
          ],
        ),
        duration: .zero,
      );
    }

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
  }
}
