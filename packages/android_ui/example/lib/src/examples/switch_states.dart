import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 对照原版「选择与开关」中的三个独立开关。前两个可点击或拖动，第三个不可操作。
class SwitchStatesExample extends StatelessWidget {
  const SwitchStatesExample({super.key});

  @override
  Widget build(BuildContext context) => MyCard(
    title: '开、关与禁用',
    child: Wrap(
      spacing: 24,
      children: [
        Div(
          semantics: .new(label: '默认开启'),
          child: const AndroidSwitch(value: true),
        ),
        Div(
          semantics: .new(label: '默认关闭'),
          child: const AndroidSwitch(),
        ),
        Div(
          semantics: .new(label: '禁用'),
          child: const AndroidSwitch(disabled: true),
        ),
      ],
    ),
  );
}
