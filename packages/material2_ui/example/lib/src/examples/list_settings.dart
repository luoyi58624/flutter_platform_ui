import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 带分割线的行程设置与确认框。
class ListSettingsExample extends StatelessWidget {
  const ListSettingsExample({super.key});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 16,
    children: [
      const DemoTitle('行程设置'),
      M2Card(
        variant: .flat,
        child: M2ListGroup(
          divider: M2Divider(),
          children: [
            for (final (icon, color, title, description) in [
              (Icons.person, Color(0xff3685eb), '领队信息', '小林 · 户外领队'),
              (Icons.access_time, Color(0xffe9a308), '集合时间', '周六 08:45 在北门集合'),
              (Icons.description, Color(0xff22a653), '活动须知', '请穿防滑鞋，自备饮用水'),
            ])
              M2ListTile(
                leading: Div(
                  style: Style(iconColor: color, iconSize: 22),
                  child: icon,
                ),
                title: title,
                onTap: (_) => M2DialogConfirm.show(context, title: title, child: description, confirmText: '知道了'),
              ),
          ],
        ),
      ),
    ],
  );
}
