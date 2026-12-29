import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Move tool bands without resetting their editing state.
class const WinRebarExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final tools = useState(const ['Bold', 'Size', 'Mark']);
    final locked = useState(false);
    final bold = useState(false);
    final marked = useState(true);
    final large = useState(false);
    final shade = useState('Mint');

    void move(String name, int index) {
      tools.value = [...tools.value]
        ..remove(name)
        ..insert(index, name);
    }

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        WinToggleButton(
          value: locked.value,
          onChanged: (v) => locked.value = v,
          child: 'Lock layout',
        ),
        WinRebar<String>(
          onReorder: locked.value ? null : move,
          bands: [
            for (final tool in tools.value)
              .new(
                value: tool,
                label: tool,
                width: tool == 'Mark' ? 130 : 104,
                child: switch (tool) {
                  'Bold' => WinToggleButton(
                    value: bold.value,
                    onChanged: (v) => bold.value = v,
                    child: 'Bold',
                  ),
                  'Size' => WinToggleButton(
                    value: large.value,
                    onChanged: (v) => large.value = v,
                    child: 'A+',
                  ),
                  _ => WinToggleSplitButton(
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
          ],
        ),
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
      ],
    );
  }
}
