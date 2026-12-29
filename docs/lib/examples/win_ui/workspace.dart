import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Keep the current folder separate from the list's scroll position.
class const WinWorkspaceExample({super.key}) extends StatefulWidget {
  @override
  State<WinWorkspaceExample> createState() => _WinWorkspaceState();
}

class _WinWorkspaceState extends State<WinWorkspaceExample> {
  String folder = 'Drafts';
  int month = 1;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 380,
    child: Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        WinTabs<String>(
          value: folder,
          tabs: const [
            .new(value: 'Drafts', label: 'Drafts'),
            .new(value: 'Sent', label: 'Sent'),
          ],
          onChanged: (v) => setState(() => folder = v),
        ),
        WinScrollStrip(
          label: 'Month',
          child: Row(
            mainAxisSize: .min,
            spacing: 6,
            children: [
              for (var m = 1; m <= 12; m++)
                WinToggleButton(
                  value: month == m,
                  onChanged: (_) => setState(() => month = m),
                  child: 'M$m',
                ),
            ],
          ),
        ),
        SizedBox(
          height: 168,
          child: WinScrollFrame(
            verticalStep: 28,
            fixedTracks: const {.vertical},
            child: Scroll(
              children: [
                for (var i = 1; i <= 40; i++)
                  Div(
                    style: const .new(height: 28, alignment: .centerLeft),
                    child: '$folder / $month / $i',
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
