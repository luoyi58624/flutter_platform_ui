import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Div, Editable, EditableState, StopPropagation;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookBuilder, HookWidget, useMemoized, useValueListenable;

import 'start.dart' show CoreExample;

/// Find and replace one match at a time.
@Preview(name: 'Find and replace', group: 'Editable', size: .new(640, 272))
Widget editFind() => const CoreExample(child: FindExample());

/// Search the live text, then replace only the selected match.
class const FindExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region commands
    const target = 'TODO';
    final editor = useMemoized(GlobalKey<EditableState>.new);

    void next() {
      final state = editor.currentState!;
      final text = state.text;
      var start = text.indexOf(target, state.selection.end);
      if (start < 0) start = text.indexOf(target);
      if (start < 0) return;
      state.setSelection(
        .new(baseOffset: start, extentOffset: start + target.length),
      );
      state.revealCaret();
    }

    void replace() {
      final state = editor.currentState!;
      final range = state.selection;
      if (range.textInside(state.text) != target) return;
      state.replaceRange(range.start, range.end, 'DONE');
    }
    // #endregion commands

    // #region toolbar
    const action = Style(
      padding: .symmetric(horizontal: 8, vertical: 5),
      color: .new(0xff075b50),
      bgColor: .new(0xffd6f1eb),
      onDisabled: .new(opacity: .45),
    );
    final toolbar = HookBuilder(
      builder: (_) {
        final state = editor.currentState!;
        final value = useValueListenable(state.editingValue);
        final count = target.allMatches(value.text).length;
        final match = value.selection.textInside(value.text) == target;
        final busy = state.isComposing;
        return Wrap(
          alignment: .center,
          crossAxisAlignment: .center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Div(child: '$count left'),
            Button(
              style: action,
              disabled: busy || count == 0,
              onTap: (_) => next(),
              child: 'Next',
            ),
            Button(
              style: action,
              disabled: busy || !match,
              onTap: (_) => replace(),
              child: 'Replace',
            ),
            Button(
              style: action,
              disabled: busy || !state.canUndo,
              onTap: (_) => state.undo(),
              child: 'Undo',
            ),
          ],
        );
      },
    );
    // #endregion toolbar

    // #region usage
    return SizedBox(
      width: 420,
      child: Editable(
        key: editor,
        initialText: 'TODO Pack\nDONE Book tickets\nTODO Check in',
        minLine: 3,
        maxLine: 4,
        retainSelectionOnBlur: true,
        style: const .new(padding: .all(12), lineHeight: 1.5),
        contentBuilder: (_, body) => Column(
          mainAxisSize: .min,
          children: [
            body,
            StopPropagation(child: toolbar),
          ],
        ),
      ),
    );
    // #endregion usage
  }
}
