import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 连续分组的主色标题与底线，正文控件使用原有编辑/选择状态。
class GroupBoxExample extends StatefulWidget {
  const GroupBoxExample({super.key});

  @override
  State<GroupBoxExample> createState() => _GroupBoxExampleState();
}

class _GroupBoxExampleState extends State<GroupBoxExample> {
  final _name = ValueNotifier('luoyi');
  final _notify = ValueNotifier(true);

  @override
  void dispose() {
    _name.dispose();
    _notify.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '账户与通知',
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        GroupBox(
          title: '账户资料',
          style: .new(
            vars: {Tokens.groupBox: GroupBoxThemeData(contentStyle: Style(padding: .fromLTRB(16, 0, 16, 16)))},
          ),
          child: Input(modelValue: _name, placeholder: '昵称', themeData: AndroidInputThemeData(clearable: true)),
        ),
        GroupBox(
          title: '通知设置',
          child: ListTile(
            title: '接收活动通知',
            trailing: Switch(modelValue: _notify),
          ),
        ),
      ],
    ),
  );
}
