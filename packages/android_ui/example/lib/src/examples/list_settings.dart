import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 带分割线的行程设置与确认框。
class ListSettingsExample extends StatelessWidget {
  const ListSettingsExample({super.key});

  @override
  Widget build(BuildContext context) => MyCard(
    title: '行程详情',
    inset: false,
    child: ListGroup(
      divider: const Padding(padding: EdgeInsetsDirectional.only(start: 72), child: Divider()),
      children: [
        const ListTile(
          leading: Icons.confirmation_number_outlined,
          title: '报名状态',
          trailing: Tag(
            style: .new(
              padding: .symmetric(horizontal: 8),
              fontSize: 12,
              vars: {Tokens.tag: AndroidTagThemeData(type: .success)},
            ),
            label: '已报名',
          ),
        ),
        for (final (icon, title, description) in const [
          (Icons.person_outline, '领队信息', '小林 · 户外领队'),
          (Icons.access_time, '集合时间', '周六 08:45 在北门集合'),
          (Icons.description_outlined, '活动须知', '请穿防滑鞋，自备饮用水'),
        ])
          ListTile(
            leading: icon,
            title: title,
            trailing: Icons.chevron_right,
            onTap: (_) => AndroidDialogConfirm.show(context, title: title, child: description, confirmText: '知道了'),
          ),
      ],
    ),
  );
}
