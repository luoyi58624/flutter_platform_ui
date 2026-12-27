import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 行程与报名状态。
class ListTileExample extends StatelessWidget {
  const ListTileExample({super.key});

  @override
  Widget build(BuildContext context) => MyCard(
    title: '行程安排',
    child: Column(
      mainAxisSize: .min,
      children: [
        M2ListTile(title: '湖畔徒步', subtitle: '周六 09:00 出发'),
        M2ListTile(
          title: '报名状态',
          trailing: M2Tag(type: .success, label: '已报名'),
        ),
      ],
    ),
  );
}
