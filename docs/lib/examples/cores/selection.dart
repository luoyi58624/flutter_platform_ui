import 'package:core_widgets/cores.dart' show Div, SelectionArea;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import 'start.dart' show CoreExample;

/// Select across blocks.
@Preview(name: 'Select across blocks', group: 'Selection', size: .new(640, 278))
Widget selectionText() => const CoreExample(child: SelectTextExample());

/// Keep the selection status outside the document.
class const SelectTextExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final selected = useState<String?>(null);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        SelectionArea(
          onSelectionChanged: (value) => selected.value = value,
          longPressSelection: .paragraph,
          child: const Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            spacing: 8,
            children: [
              Div(child: 'A morning by the lake.'),
              Div(
                style: .new(userSelect: .none, opacity: .55),
                child: 'Midday (excluded)',
              ),
              Div(child: 'A late ferry home.'),
              Div(
                style: .new(userSelect: .all),
                child: 'Ticket FD-028',
              ),
            ],
          ),
        ),
        // #endregion usage
        Div(
          child: selected.value == null
              ? 'Drag or hold the text'
              : 'Selected: ${selected.value!.length}',
        ),
      ],
    );
  }
}
