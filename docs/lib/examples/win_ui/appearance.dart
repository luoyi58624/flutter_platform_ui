import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 切换平面和 Aero 外观。
class WinAppearanceExample extends StatefulWidget {
  const WinAppearanceExample({super.key});

  @override
  State<WinAppearanceExample> createState() => _WinAppearanceExampleState();
}

class _WinAppearanceExampleState extends State<WinAppearanceExample> {
  bool aero = false;

  @override
  Widget build(BuildContext context) => ComponentProvider(
    components: WinComponents(win7: aero),
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinSwitch(label: 'Aero 外观', value: aero, onChanged: (v) => setState(() => aero = v)),
        const WinInput(placeholder: '输入内容后切换外观'),
        WinButton(primary: true, child: '切换外观', onTap: (_) => setState(() => aero = !aero)),
      ],
    ),
  );
}
