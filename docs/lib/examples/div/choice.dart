import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 选中状态由业务维护，短暂的悬停和按压由 Div 维护。
class ChoiceExample extends StatefulWidget {
  const ChoiceExample({super.key});

  @override
  State<ChoiceExample> createState() => _ChoiceExampleState();
}

class _ChoiceExampleState extends State<ChoiceExample> {
  bool following = false;

  void toggle() => setState(() => following = !following);

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      selected: following,
      style: Style(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xff075c52),
        bgColor: const Color(0xffd9f5ee),
        fontSize: 16,
        fontWeight: .w600,
        onHover: const Style(bgColor: Color(0xffb8eadd)),
        onSelected: const Style(
          bgColor: Color(0xff087568),
          color: Color(0xffffffff),
        ),
        onTap: const Style(opacity: 0.7),
        transition: const [Transition.field(.bgColor)],
      ),
      event: Event(
        cursor: SystemMouseCursors.click,
        config: const EventConfig(keyboardActivation: .button),
        onTap: (_) => toggle(),
      ),
      semantics: Semantics(
        label: '关注更新',
        button: true,
        toggled: following,
        onTap: toggle,
      ),
      child: following ? '✓  已关注' : '＋  关注更新',
    ),
  );
}
