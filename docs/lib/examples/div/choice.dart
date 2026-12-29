import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// The app owns the selection. Div handles hover and press.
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
      style: .new(
        padding: const .symmetric(horizontal: 24, vertical: 14),
        borderRadius: .circular(14),
        color: const .new(0xff075c52),
        bgColor: const .new(0xffd9f5ee),
        fontSize: 16,
        fontWeight: .w600,
        onHover: const .new(bgColor: .new(0xffb8eadd)),
        onSelected: const .new(
          bgColor: .new(0xff087568),
          color: .new(0xffffffff),
        ),
        onTap: const .new(opacity: 0.7),
        transition: const [.field(.bgColor)],
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        config: const .new(keyboardActivation: .button),
        onTap: (_) => toggle(),
      ),
      semantics: .new(
        label: 'Follow',
        button: true,
        toggled: following,
        onTap: toggle,
      ),
      child: following ? 'Following' : '+ Follow',
    ),
  );
}
