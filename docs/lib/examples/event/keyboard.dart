import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Keyboard activation.
@Preview(name: 'Keyboard activation', group: 'EventEngin', size: .new(640, 124))
Widget eventKeyboard() => const KeyboardExample();

/// Report whether the keyboard or pointer activated the button.
class KeyboardExample extends HookWidget {
  const KeyboardExample({super.key});

  @override
  Widget build(BuildContext context) {
    final count = useState(0);
    final source = useState('Click or press Tab');

    void add(String label) {
      count.value++;
      source.value = label;
    }

    return Center(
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
          value: '${count.value}',
          onTap: () => add('Voice'),
        ),
        child: count.value == 0
            ? source.value
            : '${source.value}  ·  ${count.value}',
      ),
    );
  }
}
