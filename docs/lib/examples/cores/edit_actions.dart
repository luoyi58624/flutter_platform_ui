import 'package:core_widgets/cores.dart' show Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show KeyDownEvent;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState, useFocusNode;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Trace focus, gestures and action keys.
@Preview(
  name: 'Trace focus, gestures and action keys',
  group: 'Editable',
  size: .new(640, 344),
)
Widget editActions() => const CoreExample(child: _Actions());

class _Actions extends HookWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<EditableState>.new);
    final focus = useFocusNode();
    final mode = useState('Edit');
    final intercept = useState(false);
    final events = useState(<String>[]);
    void trace(String name) => events.value = [name, ...events.value.take(2)];

    return DemoPanel(
      commands: {
        for (final label in ['Edit', 'Read only', 'Disabled'])
          label: mode.value == label ? null : () => mode.value = label,
        'Focus': mode.value == 'Disabled' ? null : focus.requestFocus,
        'Blur': focus.unfocus,
        intercept.value ? 'Normal double' : 'Double = all': () =>
            intercept.value = !intercept.value,
      },
      status: '${mode.value} · ${events.value.join(" / ")}',
      child: Editable(
        key: editor,
        focusNode: focus,
        autofocus: false,
        maxLine: 1,
        initialText: 'River walk',
        placeholder: 'Search nearby',
        placeholderStyle: const .new(color: .new(0xff688096)),
        style: const .new(
          padding: .all(12),
          bgColor: .new(0xffeef3fa),
          onDisabled: .new(opacity: .48),
        ),
        inputConfiguration: const .new(
          inputAction: .search,
          autocorrect: false,
        ),
        readOnly: mode.value == 'Read only',
        disabled: mode.value == 'Disabled',
        retainSelectionOnBlur: true,
        onTapDown: (_) => trace('down'),
        onPressed: (_) => trace('press'),
        onLongPress: (_) => trace('hold'),
        onDoubleTap: (event) {
          trace('double');
          if (intercept.value) {
            event.preventDefault();
            editor.currentState!.selectAll();
          }
        },
        onFocus: (_) => trace('focus'),
        onBlur: (_) => trace('blur'),
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent && event.logicalKey == .escape) {
            node.unfocus();
            trace('escape');
            return .handled;
          }
          return .ignored;
        },
        onAction: (action) => trace(action.name),
      ),
    );
    // #endregion usage
  }
}
