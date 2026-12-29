import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Editable, EditableState, StopPropagation;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookBuilder, HookWidget, useMemoized, useState, useValueListenable;

import 'start.dart' show CoreExample;

/// Watch the selection and restore a saved note.
@Preview(
  name: 'Save and restore a note',
  group: 'Editable',
  size: .new(640, 258),
)
Widget editCheckpoint() => const CoreExample(child: CheckpointExample());

/// Save a local checkpoint without turning the editor into a controlled field.
class const CheckpointExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region status
    const initial = 'Meet at noon.';
    final editor = useMemoized(GlobalKey<EditableState>.new);

    const action = Style(
      padding: .symmetric(horizontal: 8, vertical: 5),
      color: .new(0xff075b50),
      bgColor: .new(0xffd6f1eb),
      onDisabled: .new(opacity: .45),
    );
    final status = HookBuilder(
      builder: (_) {
        final state = editor.currentState!;
        final saved = useState(initial);
        final value = useValueListenable(state.editingValue);
        final selected = value.selection.textInside(value.text);
        final changed = value.text != saved.value;
        final busy = state.isComposing;
        final label = changed ? 'Edited' : 'Saved';
        return Padding(
          padding: const .all(12),
          child: Wrap(
            alignment: .center,
            crossAxisAlignment: .center,
            spacing: 8,
            runSpacing: 12,
            children: [
              Div(child: '${selected.characters.length} selected'),
              Div(child: busy ? 'Composing' : label),
              Button(
                style: action,
                disabled: busy || !changed,
                onTap: (_) => saved.value = state.text,
                child: 'Save',
              ),
              Button(
                style: action,
                disabled: busy || !changed,
                onTap: (_) =>
                    state.replaceRange(0, state.text.length, saved.value),
                child: 'Restore',
              ),
            ],
          ),
        );
      },
    );
    // #endregion status

    // #region usage
    return SizedBox(
      width: 420,
      child: Editable(
        key: editor,
        initialText: initial,
        placeholder: 'Write a note',
        minLine: 2,
        maxLine: 3,
        style: .new(
          padding: const .all(12),
          borderRadius: .circular(10),
          bgColor: const .new(0xffeef5fd),
          color: const .new(0xff184878),
        ),
        contentBuilder: (_, body) => Column(
          mainAxisSize: .min,
          children: [
            body,
            StopPropagation(child: status),
          ],
        ),
      ),
    );
    // #endregion usage
  }
}
