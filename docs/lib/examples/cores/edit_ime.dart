import 'package:core_widgets/cores.dart'
    show Div, EditBuffer, FlatDocument, editableImeMaxCodeUnits;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useListenable, useEffect;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Simulate an IME candidate and commit or cancel.
@Preview(
  name: 'Simulate an IME candidate and commit or cancel',
  group: 'Editable',
  size: .new(640, 336),
)
Widget editIme() => const CoreExample(child: _Ime());

class _Ime extends HookWidget {
  const _Ime();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final buffer = useMemoized(
      () => EditBuffer(
        FlatDocument('ID: 7'),
        selection: const .new(baseOffset: 4, extentOffset: 5),
      )..configure(singleLine: true, maxLength: 6),
    );
    useEffect(() => buffer.dispose, [buffer]);
    useListenable(buffer);

    void compose(String candidate) {
      buffer.applyInput(
        4,
        buffer.length,
        candidate,
        composing: .new(start: 4, end: 4 + candidate.length),
      );
    }

    final active = buffer.hasActiveImeComposition;
    final range = buffer.composing;
    return DemoPanel(
      commands: {
        'Type abc': () => compose('abc'),
        'Change': active ? () => compose('xyz') : null,
        'Commit': active ? () => buffer.finishImeComposition() : null,
        'Cancel': active
            ? () => buffer.finishImeComposition(commit: false)
            : null,
        'Undo': buffer.canUndo ? buffer.undo : null,
        'Redo': buffer.canRedo ? buffer.redo : null,
      },
      status:
          'Committed ${buffer.committedTextLength}/${buffer.maxLength} · total ${buffer.length}\n'
          '${active ? "IME [${range.start}, ${range.end})" : "No candidate"} · budget $editableImeMaxCodeUnits',
      child: Div(
        style: .new(
          padding: const .all(16),
          fontSize: 20,
          bgColor: .new(active ? 0xffffecd1 : 0xffe2f5f0),
        ),
        child: buffer.value.text,
      ),
    );
    // #endregion usage
  }
}
