import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 短提示与可撤销消息。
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
          const Text('已归档'),
          M2Button(
            variant: .text,
            child: '撤销',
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
        message: '仅显示一条短提示',
        child: M2Button(
          variant: .outline,
          child: '保存',
          onTap: (_) => M2Toast.show(context, '已保存'),
        ),
      ),
      M2Button(
        type: .primary,
        disabled: archived,
        child: archived ? '已归档' : '归档',
        onTap: (_) => archive(),
      ),
    ],
  );
}
