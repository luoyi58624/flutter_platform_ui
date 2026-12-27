import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 连续分组的主色标题与底线，正文控件使用原有编辑/选择状态。
class GroupBoxExample extends StatelessWidget {
  const GroupBoxExample({super.key});

  @override
  Widget build(BuildContext context) => MyCard(
    title: '账户与通知',
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        M2GroupBox(
          title: '账户资料',
          contentStyle: Style(padding: .fromLTRB(16, 0, 16, 16)),
          child: M2Input(value: 'luoyi', placeholder: '昵称', clearable: true),
        ),
        M2GroupBox(
          title: '通知设置',
          child: M2ListTile(title: '接收活动通知', trailing: M2Switch(value: true)),
        ),
      ],
    ),
  );
}
