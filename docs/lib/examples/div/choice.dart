import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Follow.
@Preview(name: 'Follow', group: 'Div', size: .new(640, 128))
Widget divChoice() => const ChoiceExample();

/// The app owns the selection. Div handles hover and press.
class ChoiceExample extends HookWidget {
  const ChoiceExample({super.key});

  @override
  Widget build(BuildContext context) {
    final following = useState(false);

    void toggle() => following.value = !following.value;

    return Center(
      child: Div(
        selected: following.value,
        style: .new(
          padding: const .symmetric(horizontal: 24, vertical: 14),
          borderRadius: .circular(14),
          color: const .new(0xff075c52),
          bgColor: const .new(0xffd9f5ee),
          fontSize: 16,
          fontWeight: .w600,
          cursor: SystemMouseCursors.click,
          onHover: const .new(bgColor: .new(0xffb8eadd)),
          onSelected: const .new(
            bgColor: .new(0xff087568),
            color: .new(0xffffffff),
          ),
          onTap: const .new(opacity: 0.7),
          transition: const [.field(.bgColor)],
        ),
        event: .new(
          config: const .new(keyboardActivation: .button),
          onTap: (_) => toggle(),
        ),
        semantics: .new(
          label: 'Follow',
          button: true,
          toggled: following.value,
          onTap: toggle,
        ),
        child: following.value ? 'Following' : '+ Follow',
      ),
    );
  }
}
