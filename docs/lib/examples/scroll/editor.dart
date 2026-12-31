import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;

import '../picker.dart';
import 'action.dart';

/// Wrap long lines and jump to a logical line.
@Preview(name: 'Wrap and jump to a line', group: 'Scroll', size: .new(640, 392))
Widget scrollEditor() => const ScrollEditor();

/// Navigate the document without moving the selection or replacing the text.
class const ScrollEditor({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final editor = useMemoized(GlobalKey<EditableState>.new);
    return Picker(
      const ['Long', 'Wrap'],
      (mode) => Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          // #region usage
          SizedBox(
            height: 184,
            child: Editable(
              key: editor,
              softWrap: mode == 1,
              style: .new(
                borderRadius: .circular(10),
                bgColor: const .new(0xffeef5fd),
                color: const .new(0xff184878),
                padding: const .all(12),
              ),
              initialText: [
                for (var i = 1; i <= 100; i++)
                  '$i    Cross the bridge, pass the park and the lighthouse, then stop outside the train station at the end of line $i.',
              ].join('\n'),
            ),
          ),
          // #endregion usage
          // #region actions
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Jump(
                label: 'Line 80',
                run: () => editor.currentState?.revealLine(79),
              ),
              Jump(
                label: 'Line start',
                run: () => editor.currentState?.scrollState?.scrollTo(x: 0),
              ),
            ],
          ),
          // #endregion actions
        ],
      ),
    );
  }
}
