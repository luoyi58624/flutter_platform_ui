import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:android_ui/android_ui.dart';

/// 两个独立的偏好设置，由开关和复选框各自维护当前值。
class SwitchPreview extends StatelessWidget {
  const SwitchPreview({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: .min,
    children: [
      Row(
        children: [
          Expanded(child: Text('开启消息通知')),
          AndroidSwitch(key: Key('notify'), value: true),
        ],
      ),
      AndroidDivider(),
      Row(
        children: [
          Expanded(child: Text('同步到云端')),
          AndroidCheckbox<bool>.toggle(key: Key('sync'), value: true),
        ],
      ),
    ],
  );
}
