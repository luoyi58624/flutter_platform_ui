import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Reorder and lock tool bands.
@Preview(
  name: 'Reorder and lock tool bands',
  group: 'Windows',
  size: .new(640, 310),
)
Widget winRebar() => const WinStartExample(child: WinRebarExample());

/// Move tool bands without resetting their editing state.
class const WinRebarExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final locked = useState(false);
    final bold = useState(false);
    final marked = useState(true);
    final large = useState(false);
    final shade = useState('Mint');

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        WinToggleButton(
          value: locked.value,
          onChanged: (v) => locked.value = v,
          child: 'Lock layout',
        ),
        // #region usage
        ToolBands(
          locked: locked.value,
          widths: const {'Mark': 130},
          toolsByName: {
            'Bold': WinToggleButton(
              value: bold.value,
              onChanged: (v) => bold.value = v,
              child: 'Bold',
            ),
            'Size': WinToggleButton(
              value: large.value,
              onChanged: (v) => large.value = v,
              child: 'A+',
            ),
            'Mark': WinToggleSplitButton(
              value: marked.value,
              onChanged: (v) => marked.value = v,
              menuLabel: 'Choose ink',
              items: [
                for (final name in ['Mint', 'Gold'])
                  .new(title: name, onPressed: () => shade.value = name),
              ],
              child: shade.value,
            ),
          },
        ),
        // #endregion usage
        // #region preview
        Text(
          'Meeting',
          style: .new(
            fontWeight: bold.value ? .bold : .normal,
            fontSize: large.value ? 22 : 16,
            color: marked.value ? const .new(0xff193334) : null,
            bgColor: marked.value
                ? .new(shade.value == 'Mint' ? 0xffaaf1d5 : 0xffffdf82)
                : null,
          ),
        ),
        // #endregion preview
      ],
    );
  }
}

// #region implementation
/// Keep the order of a fixed set of bands when their controls change.
class const ToolBands({
  super.key,
  required final bool locked,
  required final Map<String, Widget> toolsByName,
  final Map<String, double> widths = const {},
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final order = useState(toolsByName.keys.toList());

    void move(String name, int index) {
      order.value = [...order.value]
        ..remove(name)
        ..insert(index, name);
    }

    return WinRebar<String>(
      onReorder: locked ? null : move,
      bands: [
        for (final tool in order.value)
          .new(
            value: tool,
            label: tool,
            width: widths[tool] ?? 104,
            child: toolsByName[tool]!,
          ),
      ],
    );
  }
}
// #endregion implementation
