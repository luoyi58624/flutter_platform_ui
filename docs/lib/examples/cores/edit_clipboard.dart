import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Copy, cut and paste a selection.
@Preview(
  name: 'Copy, cut and paste a selection',
  group: 'Editable',
  size: .new(640, 338),
)
Widget editClipboard() => const CoreExample(child: _Clipboard());

class _Clipboard extends HookWidget {
  const _Clipboard();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<EditableState>.new);
    final group = useMemoized(Object.new);
    final readOnly = useState(false);
    final mask = useState(false);
    final status = useState('Select text, then choose a command');

    Future<void> run(Future<void> Function(EditableState) command) async {
      final state = editor.currentState!;
      final before = state.text;
      await command(state);
      if (!context.mounted) return;
      status.value = state.text == before
          ? 'Text unchanged'
          : 'Length: ${state.text.length}';
    }

    return TapRegion(
      groupId: group,
      child: DemoPanel(
        commands: {
          'All': () => editor.currentState!.selectAll(),
          'Copy': mask.value
              ? null
              : () => run((state) => state.copySelection()),
          'Cut': readOnly.value || mask.value
              ? null
              : () => run((state) => state.cutSelection()),
          'Paste': readOnly.value
              ? null
              : () => run((state) => state.pasteText()),
          'Undo': readOnly.value ? null : () => editor.currentState!.undo(),
          readOnly.value ? 'Edit' : 'Read only': () =>
              readOnly.value = !readOnly.value,
          mask.value ? 'Show' : 'Mask': () => mask.value = !mask.value,
        },
        status: status.value,
        child: Editable(
          key: editor,
          tapRegionGroupId: group,
          maxLine: 1,
          initialText: 'Sample only',
          placeholder: 'Paste here',
          readOnly: readOnly.value,
          obscuringCharacter: mask.value ? '•' : null,
          retainSelectionOnBlur: true,
          style: const .new(padding: .all(12), bgColor: .new(0xffeaf6f4)),
        ),
      ),
    );
    // #endregion usage
  }
}
