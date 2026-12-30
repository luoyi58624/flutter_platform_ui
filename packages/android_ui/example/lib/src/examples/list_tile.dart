import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 点击行程切换当前项目，时间放在行尾。
class ListTileExample extends StatefulWidget {
  const ListTileExample({super.key});

  @override
  State<ListTileExample> createState() => _ListTileExampleState();
}

class _ListTileExampleState extends State<ListTileExample> {
  static const _stops = [
    (Icons.place, '北门集合', '领队 · 小林', '08:45'),
    (Icons.directions_walk, '湖畔徒步', '全程 3 公里', '09:00'),
    (Icons.photo_camera, '自由活动', '拍照 30 分钟', '10:30'),
  ];
  String _current = '09:00';

  @override
  Widget build(BuildContext context) => MyCard(
    title: '周六行程',
    inset: false,
    child: AndroidListGroup(
      children: [
        for (final (icon, title, detail, time) in _stops)
          AndroidListTile(
            leading: icon,
            title: title,
            subtitle: detail,
            trailing: time,
            selected: _current == time,
            onTap: (_) => setState(() => _current = time),
          ),
      ],
    ),
  );
}
