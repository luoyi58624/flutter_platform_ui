import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Share a selection across list and grid views.
@Preview(
  name: 'Share a selection across list and grid views',
  group: 'Windows',
  size: .new(640, 362),
)
Widget winLists() => const WinStartExample(child: WinListsExample());

/// Share a selection across list and grid views.
class const WinListsExample({super.key}) extends HookWidget {
  // #region options
  static const options = <SelectOption<String>>[
    .new(value: 'Blue'),
    .new(value: 'Green'),
    .new(value: 'Red'),
    .new(value: 'Gold'),
  ];
  // #endregion options

  @override
  Widget build(BuildContext context) {
    // #region selection
    final selected = useState<Set<String>>(const {'Blue'});
    final grid = useState(false);

    void change(Set<String> values) => selected.value = values;
    // #endregion selection

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinSwitch(
          label: 'Grid',
          value: grid.value,
          onChanged: (v) => grid.value = v,
        ),
        // #region usage
        SizedBox(
          height: 152,
          child: grid.value
              ? WinGridView<String>(
                  options: options,
                  selected: selected.value,
                  onChanged: change,
                  mode: .extended,
                  minItemWidth: 84,
                  itemHeight: 56,
                  itemBuilder: (_, item) => Center(child: Text(item.value)),
                )
              : WinListBox<String>(
                  options: options,
                  selected: selected.value,
                  onChanged: change,
                  mode: .checked,
                ),
        ),
        // #endregion usage
        Text('Selected: ${selected.value.length}'),
      ],
    );
  }
}
