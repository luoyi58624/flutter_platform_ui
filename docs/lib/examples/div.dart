import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

// #region choice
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
        onSelected: const Style(bgColor: Color(0xff087568), color: Color(0xffffffff)),
        onTap: const Style(opacity: 0.7),
        transition: const [Transition.field(.bgColor)],
      ),
      event: Event(
        cursor: SystemMouseCursors.click,
        config: const EventConfig(keyboardActivation: .button),
        onTap: (_) => toggle(),
      ),
      semantics: Semantics(label: '关注更新', button: true, toggled: following, onTap: toggle),
      child: following ? '✓  已关注' : '＋  关注更新',
    ),
  );
}
// #endregion choice

// #region live
/// 不重建卡片：直接把通知源交给文本节点。
class LiveTextExample extends StatefulWidget {
  const LiveTextExample({super.key});

  @override
  State<LiveTextExample> createState() => _LiveTextExampleState();
}

class _LiveTextExampleState extends State<LiveTextExample> {
  final count = ValueNotifier<int>(0);

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: Style(
        vars: const {'accent': Color(0xff6551bb)},
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        borderRadius: BorderRadius.circular(16),
        bgColor: const Color(0xfff1eeff),
        color: const Color(0xff44367b),
      ),
      event: Event(cursor: SystemMouseCursors.click, onTap: (_) => count.value++),
      child: Builder(
        builder: (context) {
          final accent = Div.of(context).getVar<Color>('accent');
          return Row(
            mainAxisSize: .min,
            children: [
              const Div(child: '点击签到'),
              const SizedBox(width: 20),
              Div(
                style: Style(color: accent, fontSize: 26, fontWeight: .bold),
                child: count,
              ),
            ],
          );
        },
      ),
    ),
  );
}
// #endregion live
