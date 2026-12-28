import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 卡片里的通知设置。
class M2SettingsExample extends StatefulWidget {
  const M2SettingsExample({super.key});

  @override
  State<M2SettingsExample> createState() => _M2SettingsExampleState();
}

class _M2SettingsExampleState extends State<M2SettingsExample> {
  bool enabled = true;
  bool sound = false;

  @override
  Widget build(BuildContext context) => M2Card(
    child: Column(
      mainAxisSize: .min,
      children: [
        M2Switch.tile(
          title: '消息提醒',
          subtitle: enabled ? '已开启' : '暂停所有提醒',
          value: enabled,
          onChanged: (v) => setState(() => enabled = v),
        ),
        const M2Divider(),
        M2ListGroup(
          children: [
            M2ListTile(
              leading: Icons.volume_up,
              title: '提示音',
              disabled: !enabled,
              trailing: M2Switch(
                disabled: !enabled,
                value: sound,
                onChanged: (v) => setState(() => sound = v),
              ),
            ),
            M2ListTile(
              leading: Icons.notifications,
              title: '未读消息',
              trailing: '3 条',
            ),
          ],
        ),
      ],
    ),
  );
}
