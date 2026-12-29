import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Compare a toast and an undoable message.
class M2FeedbackExample extends StatefulWidget {
  const M2FeedbackExample({super.key});

  @override
  State<M2FeedbackExample> createState() => _M2FeedbackExampleState();
}

class _M2FeedbackExampleState extends State<M2FeedbackExample> {
  bool archived = false;
  NoticeController? notice;

  @override
  void dispose() {
    notice?.close();
    super.dispose();
  }

  void archive() {
    setState(() => archived = true);
    notice = M2Message.show(
      context,
      Row(
        mainAxisSize: .min,
        children: [
          const Text('Archived'),
          M2Button(
            variant: .text,
            child: 'Undo',
            onTap: (_) {
              notice?.close();
              if (mounted) setState(() => archived = false);
            },
          ),
        ],
      ),
      duration: .zero,
    );
  }

  @override
  Widget build(BuildContext context) => Wrap(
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
        disabled: archived,
        child: archived ? 'Archived' : 'Archive',
        onTap: (_) => archive(),
      ),
    ],
  );
}
