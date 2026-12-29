import 'package:core_widgets/base_widgets.dart' show Button, Input;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookBuilder, HookWidget, useValueListenable, useValueNotifier;

import '../cores/start.dart' show CoreExample;

/// Compose a short note and clear it.
@Preview(
  name: 'Compose a short note and clear it',
  group: 'Base widgets',
  size: .new(640, 260),
)
Widget baseTextarea() => const CoreExample(child: BaseTextareaExample());

/// Compose a short note and clear it.
class const BaseTextareaExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final note = useValueNotifier('First draft');

    return SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          NoteField(note: note, limit: 80),
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              HookBuilder(
                builder: (_) {
                  final text = useValueListenable(note);
                  return Div(child: '${text.characters.length} / 80');
                },
              ),
              Button(onTap: (_) => note.value = '', child: 'Clear'),
            ],
          ),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Grow the editor until four lines, then scroll its contents.
class const NoteField({
  super.key,
  required final ValueNotifier<String> note,
  required final int limit,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Input.textarea(
    modelValue: note,
    placeholder: 'Write a note...',
    maxLength: limit,
    autosize: true,
    minLine: 2,
    maxLine: 4,
    style: .new(
      padding: const .all(12),
      borderRadius: .circular(10),
      bgColor: const .new(0xfff2f5fa),
      color: const .new(0xff263c5d),
      onFocus: const .new(border: .all(borderColor: .new(0xff285ac9))),
    ),
  );
}
// #endregion implementation
