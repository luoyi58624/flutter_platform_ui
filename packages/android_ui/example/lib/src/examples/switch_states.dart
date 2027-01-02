import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 对照原版「选择与开关」中的三个独立开关。前两个可点击或拖动，第三个不可操作。
class SwitchStatesExample extends StatefulWidget {
  const SwitchStatesExample({super.key});

  @override
  State<SwitchStatesExample> createState() => _SwitchStatesExampleState();
}

class _SwitchStatesExampleState extends State<SwitchStatesExample> {
  bool _enabled = true;

  @override
  Widget build(BuildContext context) => MyCard(
    title: '开、关与禁用',
    child: Wrap(
      spacing: 24,
      children: [
        Div(
          semantics: .new(label: '默认开启'),
          child: Switch(value: _enabled, onChanged: (next) => setState(() => _enabled = next)),
        ),
        Div(
          semantics: .new(label: '默认关闭'),
          child: const Switch(),
        ),
        Div(
          semantics: .new(label: '禁用'),
          child: const Switch(disabled: true),
        ),
      ],
    ),
  );
}
