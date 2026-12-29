import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Report whether the keyboard or pointer activated the button.
class KeyboardExample extends StatefulWidget {
  const KeyboardExample({super.key});

  @override
  State<KeyboardExample> createState() => _KeyboardExampleState();
}

class _KeyboardExampleState extends State<KeyboardExample> {
  int count = 0;
  String source = 'Click or press Tab';

  void add(String label) => setState(() {
    count++;
    source = label;
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: .new(
        width: 238,
        height: 66,
        alignment: .center,
        color: const .new(0xffffffff),
        bgColor: const .new(0xff116d61),
        borderRadius: .circular(12),
        onFocus: const .new(
          outline: .new(outlineColor: .new(0xffcf8522), outlineWidth: 3),
        ),
        onTap: const .new(opacity: .75),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        config: const .new(keyboardActivation: .button),
        onTapDown: (e) => e.requestFocus(),
        onTap: (e) => add(e.keyEvent == null ? 'Click' : 'Key'),
      ),
      semantics: .new(
        button: true,
        label: 'Add one',
        value: '$count',
        onTap: () => add('Voice'),
      ),
      child: count == 0 ? source : '$source  ·  $count',
    ),
  );
}
