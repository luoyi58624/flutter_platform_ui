import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Compare user input and direct replacement.
@Preview(
  name: 'Compare user input and direct replacement',
  group: 'Editable',
  size: .new(640, 333),
)
Widget editInput() => const CoreExample(child: _Input());

class _Input extends HookWidget {
  const _Input();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<EditableState>.new);
    final status = useState('Try the same value through both paths');
    const sample = 'a1234';

    void apply(void Function(EditableState state) change) {
      final state = editor.currentState!;
      state.closeHistoryRun();
      change(state);
      status.value =
          'Length ${state.committedTextLength} · undo ${state.canUndo} · redo ${state.canRedo}';
    }

    return DemoPanel(
      commands: {
        'Insert': () => apply(
          (s) =>
              s.insertText(sample, range: .new(start: 0, end: s.text.length)),
        ),
        'Replace': () => apply(
          (s) => s.replaceRange(
            0,
            s.text.length,
            sample,
            selection: const .collapsed(offset: 1),
          ),
        ),
        'Undo': () => apply((s) => s.undo()),
        'Redo': () => apply((s) => s.redo()),
        'Reset': () => apply(
          (s) => s.replaceRange(0, s.text.length, '0', addToHistory: false),
        ),
      },
      status: status.value,
      child: Editable(
        key: editor,
        initialText: '0',
        maxLine: 1,
        inputRules: (
          maxLength: 3,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        style: const .new(padding: .all(12), bgColor: .new(0xffeaf6f4)),
      ),
    );
    // #endregion usage
  }
}
