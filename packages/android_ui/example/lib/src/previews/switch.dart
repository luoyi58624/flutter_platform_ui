import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:android_ui/android_ui.dart';

/// 两项偏好分别绑定自己的模型，不需要手动回写 onChanged。
class SwitchPreview extends StatefulWidget {
  const SwitchPreview({super.key});

  @override
  State<SwitchPreview> createState() => _SwitchPreviewState();
}

class _SwitchPreviewState extends State<SwitchPreview> {
  final _notify = ValueNotifier(true);
  final _sync = ValueNotifier(true);

  @override
  void dispose() {
    _notify.dispose();
    _sync.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    children: [
      Row(
        children: [
          Expanded(child: Text('开启消息通知')),
          Switch(key: const .new('notify'), modelValue: _notify),
        ],
      ),
      Divider(),
      Row(
        children: [
          Expanded(child: Text('同步到云端')),
          Checkbox<bool>.toggle(key: const .new('sync'), modelValue: _sync),
        ],
      ),
    ],
  );
}
