import 'package:core_widgets/cores.dart' show Div, EditBuffer, FlatDocument;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useEffect, useRef, useListenable;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Compare selection and text notifications.
@Preview(
  name: 'Compare selection and text notifications',
  group: 'Editable',
  size: .new(640, 384),
)
Widget editSignals() => const CoreExample(child: _Signals());

class _Signals extends HookWidget {
  const _Signals();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final buffer = useMemoized(() => EditBuffer(FlatDocument('Ink')));
    useEffect(() => buffer.dispose, [buffer]);
    final edits = useRef(0);
    final changes = useRef(0);
    useEffect(() {
      void countEdits() => edits.value++;
      void countChanges() => changes.value++;
      buffer.textChanges.addListener(countEdits);
      buffer.addListener(countChanges);
      return () {
        buffer.textChanges.removeListener(countEdits);
        buffer.removeListener(countChanges);
      };
    }, [buffer]);
    useListenable(buffer);
    // #endregion usage

    // #region commands
    final selection = buffer.selection;
    return DemoPanel(
      commands: {
        'All': buffer.selectAll,
        'Affinity': selection.isCollapsed
            ? null
            : () {
                buffer.syncMouseCaretAffinity(
                  selection.copyWith(
                    affinity: selection.affinity == .upstream
                        ? .downstream
                        : .upstream,
                  ),
                );
              },
        'End': () => buffer.setSelection(.collapsed(offset: buffer.length)),
        'Swap': () => buffer.replaceRange(
          0,
          buffer.length,
          buffer.text == 'Ink' ? 'Pen' : 'Ink',
        ),
        'Undo': buffer.canUndo ? buffer.undo : null,
      },
      status:
          'All ${changes.value} · text ${edits.value}\n${selection.affinity.name} · selected: ${buffer.selectedText.isEmpty ? "—" : buffer.selectedText}',
      child: Div(
        style: const .new(
          padding: .all(16),
          bgColor: .new(0xffecf4fb),
          fontSize: 19,
        ),
        child: '${buffer.text}   [${selection.start}, ${selection.end})',
      ),
    );
    // #endregion commands
  }
}
