import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Toggle, split and drop-down buttons.
class const WinActionsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final bold = useState(false);
    final format = useState('PDF');
    final result = useState('Ready');

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        WinToggleButton(
          value: bold.value,
          onChanged: (v) => bold.value = v,
          child: 'Bold',
        ),
        Wrap(
          alignment: .center,
          spacing: 10,
          runSpacing: 10,
          children: [
            WinSplitButton(
              menuLabel: 'Choose format',
              onPressed: () => result.value = 'Exported: ${format.value}',
              items: [
                for (final type in ['PDF', 'SVG', 'PNG'])
                  .new(title: type, onPressed: () => format.value = type),
              ],
              child: 'Export ${format.value}',
            ),
            WinDropDownButton(
              items: [
                for (final mode in ['Draft', 'Final'])
                  .new(title: mode, onPressed: () => result.value = mode),
              ],
              child: 'Mode',
            ),
          ],
        ),
        Text(result.value, style: .new(fontWeight: bold.value ? .w700 : .w400)),
      ],
    );
  }
}
