import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:android_ui/android_ui.dart';

/// 主按钮保存，描边按钮重置，文字按钮查看更多。
class ButtonPreview extends StatefulWidget {
  const ButtonPreview({super.key, required this.onMore});

  /// 由外层页面决定「更多」打开哪个示例。
  final VoidCallback onMore;

  @override
  State<ButtonPreview> createState() => _ButtonPreviewState();
}

class _ButtonPreviewState extends State<ButtonPreview> {
  int _saves = 0;

  @override
  Widget build(BuildContext context) {
    final muted = Div.of(context).textColor.withValues(alpha: .66);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      spacing: 12,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: .center,
          children: [
            AndroidButton(
              key: const Key('save'),
              type: .primary,
              onTap: (_) {
                setState(() => _saves++);
                AndroidMessage.show(context, '已保存更改', duration: const Duration(milliseconds: 1200));
              },
              child: '保存更改',
            ),
            AndroidButton(type: .primary, variant: .outline, onTap: (_) => setState(() => _saves = 0), child: '重置'),
            AndroidButton(type: .primary, variant: .text, onTap: (_) => widget.onMore(), child: '更多'),
          ],
        ),
        Text(
          _saves == 0 ? '点击按钮查看波纹与消息反馈' : '已保存 $_saves 次',
          style: .new(color: muted, fontSize: 13, direction: .ltr),
        ),
      ],
    );
  }
}
