import 'package:core_widgets/cores.dart' show Div, EditBuffer, FlatDocument;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useListenable, useEffect, useRef, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Undo text and formatting in one history.
@Preview(
  name: 'Undo text and formatting in one history',
  group: 'Editable',
  size: .new(640, 382),
)
Widget editHistory() => const CoreExample(child: _History());

class _History extends HookWidget {
  const _History();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final bold = useRef(false);
    final buffer = useMemoized(
      () => EditBuffer(FlatDocument('A'))
        ..captureHistoryState = () {
          final snapshot = bold.value;
          return () => bold.value = snapshot;
        },
    );
    useEffect(() => buffer.dispose, [buffer]);
    useListenable(buffer);
    final log = useState('Insert twice, then toggle bold');

    useEffect(() {
      buffer.onReplaced = (edit) {
        log.value =
            'At ${edit.start} · removed ${edit.removed.length} · added ${edit.inserted.length}';
      };
      return () => buffer.onReplaced = null;
    }, [buffer]);
    // #endregion usage

    // #region commands
    return DemoPanel(
      commands: {
        'Insert': buffer.length >= 12 ? null : () => buffer.insertText('b'),
        'Split': () {
          buffer.closeHistoryRun();
          log.value = 'Next input starts a new step';
        },
        'Bold': () => buffer.changeHistoryState(() => bold.value = !bold.value),
        'Undo': buffer.canUndo ? buffer.undo : null,
        'Redo': buffer.canRedo ? buffer.redo : null,
        'Reset': () {
          bold.value = false;
          buffer.reset(FlatDocument('A'));
          buffer.setSelection(const .collapsed(offset: 1));
          log.value = 'History cleared';
        },
      },
      status:
          'Undo ${buffer.undoDepth} · redo ${buffer.redoDepth} · rev ${buffer.docRevision}\n${log.value}',
      child: Div(
        style: .new(
          padding: const .all(12),
          bgColor: const .new(0xffeaf2fb),
          fontWeight: bold.value ? .w800 : .w400,
          fontSize: 20,
        ),
        child: buffer.getText(0, buffer.length),
      ),
    );
    // #endregion commands
  }
}
