import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Switch between flat and Aero presets.
class WinAppearanceExample extends StatefulWidget {
  const WinAppearanceExample({super.key});

  @override
  State<WinAppearanceExample> createState() => _WinAppearanceExampleState();
}

class _WinAppearanceExampleState extends State<WinAppearanceExample> {
  bool aero = false;

  @override
  Widget build(BuildContext context) => ComponentProvider(
    components: WinComponents(win7: aero, labels: .english),
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinSwitch(
          label: 'Aero',
          value: aero,
          onChanged: (v) => setState(() => aero = v),
        ),
        const WinInput(placeholder: 'Type here first'),
        WinButton(
          primary: true,
          child: 'Switch look',
          onTap: (_) => setState(() => aero = !aero),
        ),
      ],
    ),
  );
}
