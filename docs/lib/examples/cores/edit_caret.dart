import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState, useFocusNode;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Tune caret motion and selection controls.
@Preview(
  name: 'Tune caret motion and selection controls',
  group: 'Editable',
  size: .new(640, 426),
)
Widget editCaret() => const CoreExample(child: _Caret());

class _Caret extends HookWidget {
  const _Caret();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final key = useMemoized(GlobalKey<EditableState>.new);
    final focus = useFocusNode();
    final mode = useState('Pulse');
    final extend = useState(true);
    final tools = useState(true);
    final selection = useState(true);
    final underline = useState(true);

    return DemoPanel(
      commands: {
        for (final next in ['Pulse', 'Steady', 'Hidden'])
          next: () {
            mode.value = next;
            focus.requestFocus();
          },
        'Select all': () => key.currentState!.selectAll(),
        'Fill lines': () => extend.value = !extend.value,
        'Tools': () => tools.value = !tools.value,
        'Drag': () => selection.value = !selection.value,
        'IME line': () => underline.value = !underline.value,
      },
      status:
          '${mode.value} · fill ${extend.value} · tools ${tools.value}\nDrag ${selection.value} · underline ${underline.value}',
      child: Editable(
        key: key,
        focusNode: focus,
        initialText: 'Select two lines.\nTry a long press.',
        minLine: 2,
        maxLine: 2,
        style: const .new(padding: .all(10), bgColor: .new(0xfff1f4fc)),
        caretStyle: mode.value == 'Hidden'
            ? .hidden
            : .new(
                visible: true,
                color: const .new(0xff6251cf),
                width: 3,
                height: 19,
                radius: 1.5,
                offset: const .new(0, 1),
                showInSelection: true,
                motionDuration: const .new(milliseconds: 140),
                motionCurve: Curves.easeOut,
                blink: mode.value == 'Steady'
                    ? .none
                    : const .new(
                        enabled: true,
                        onDuration: .new(milliseconds: 550),
                        offDuration: .new(milliseconds: 320),
                        resumeDelay: .new(milliseconds: 450),
                        fadeDuration: .new(milliseconds: 120),
                        fadeCurve: Curves.easeInOut,
                      ),
              ),
        // #region selection
        composingUnderline: underline.value,
        enableInteractiveSelection: selection.value,
        selectionRadius: 5,
        selectionExtendToLineEnd: extend.value,
        retainSelectionOnBlur: true,
        selectionHandleColor: const .new(0xff6251cf),
        enabledSelectionHandles: tools.value,
        enabledMagnifier: tools.value,
        enabledSelectionToolbar: tools.value,
        enabledContextMenu: tools.value,
        // #endregion selection
      ),
    );
    // #endregion usage
  }
}
