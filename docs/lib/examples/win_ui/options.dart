import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Group mutually exclusive settings.
class WinOptionsExample extends StatefulWidget {
  const WinOptionsExample({super.key});

  @override
  State<WinOptionsExample> createState() => _WinOptionsExampleState();
}

class _WinOptionsExampleState extends State<WinOptionsExample> {
  bool expanded = true;
  bool copies = false;
  String mode = 'Local';

  @override
  Widget build(BuildContext context) => WinGroupBox(
    title: 'Backup',
    child: Column(
      mainAxisSize: .min,
      children: [
        WinExpander(
          title: 'Location',
          detail: mode,
          expanded: expanded,
          onChanged: (v) => setState(() => expanded = v),
          child: Wrap(
            children: [
              for (final name in ['Local', 'Cloud'])
                WinRadio(
                  label: name,
                  value: mode == name,
                  onChanged: (_) => setState(() => mode = name),
                ),
            ],
          ),
        ),
        WinCheckbox(
          label: 'Keep last version',
          value: copies,
          onChanged: (v) => setState(() => copies = v),
        ),
      ],
    ),
  );
}
