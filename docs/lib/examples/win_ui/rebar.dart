import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Move tool bands without resetting their editing state.
class const WinRebarExample({super.key}) extends StatefulWidget {
  @override
  State<WinRebarExample> createState() => _WinRebarState();
}

class _WinRebarState extends State<WinRebarExample> {
  final tools = ['Bold', 'Size', 'Mark'];
  bool locked = false;
  bool bold = false;
  bool marked = true;
  bool large = false;
  String shade = 'Mint';

  void move(String name, int index) => setState(() {
    tools.remove(name);
    tools.insert(index, name);
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      WinToggleButton(
        value: locked,
        onChanged: (v) => setState(() => locked = v),
        child: 'Lock layout',
      ),
      WinRebar<String>(
        onReorder: locked ? null : move,
        bands: [
          for (final tool in tools)
            .new(
              value: tool,
              label: tool,
              width: tool == 'Mark' ? 130 : 104,
              child: switch (tool) {
                'Bold' => WinToggleButton(
                  value: bold,
                  onChanged: (v) => setState(() => bold = v),
                  child: 'Bold',
                ),
                'Size' => WinToggleButton(
                  value: large,
                  onChanged: (v) => setState(() => large = v),
                  child: 'A+',
                ),
                _ => WinToggleSplitButton(
                  value: marked,
                  onChanged: (v) => setState(() => marked = v),
                  menuLabel: 'Choose ink',
                  items: [
                    for (final name in ['Mint', 'Gold'])
                      .new(
                        title: name,
                        onPressed: () => setState(() => shade = name),
                      ),
                  ],
                  child: shade,
                ),
              },
            ),
        ],
      ),
      Text(
        'Meeting',
        style: .new(
          fontWeight: bold ? .bold : .normal,
          fontSize: large ? 22 : 16,
          color: marked ? const .new(0xff193334) : null,
          bgColor: marked
              ? .new(shade == 'Mint' ? 0xffaaf1d5 : 0xffffdf82)
              : null,
        ),
      ),
    ],
  );
}
