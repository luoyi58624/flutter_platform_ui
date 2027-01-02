import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 主开关只控制子项的可用性，关闭后保留用户的偏好。
class SwitchExample extends StatefulWidget {
  const SwitchExample({super.key});

  @override
  State<SwitchExample> createState() => _SwitchExampleState();
}

class _SwitchExampleState extends State<SwitchExample> {
  final _notifications = ValueNotifier(true);
  final _reminders = ValueNotifier(true);

  @override
  void dispose() {
    _notifications.dispose();
    _reminders.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '通知偏好',
    child: ListGroup(
      children: [
        Switch(
          key: const Key('notifications'),
          labelBuilder: (indicator) => ListTile(title: '接收通知', subtitle: '关闭后保留偏好', trailing: indicator),
          modelValue: _notifications,
        ),
        const Divider(),
        ValueListenableBuilder<bool>(
          valueListenable: _notifications,
          builder: (_, enabled, _) => Column(
            children: [
              Switch(label: '日程提醒', modelValue: _reminders, disabled: !enabled),
              Switch(label: '邮件摘要', disabled: !enabled),
            ],
          ),
        ),
        const Divider(),
        const _SyncSetting(),
      ],
    ),
  );
}

/// 模拟保存的等待时间；演示期间可继续修改其它选项。
class _SyncSetting extends StatefulWidget {
  const _SyncSetting();

  @override
  State<_SyncSetting> createState() => _SyncSettingState();
}

class _SyncSettingState extends State<_SyncSetting> {
  String _status = '仅此设备';

  Future<void> _save(bool sync) async {
    setState(() => _status = '正在保存…');
    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (mounted) setState(() => _status = sync ? '已同步到其他设备' : '仅此设备');
  }

  @override
  Widget build(BuildContext context) => Switch(
    key: const Key('sync'),
    labelBuilder: (indicator) => ListTile(title: '跨设备同步', subtitle: _status, trailing: indicator),
    onChanged: _save,
  );
}
