import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Inspect text with a magnifier.
class const WinMagnifierExample({super.key}) extends StatefulWidget {
  @override
  State<WinMagnifierExample> createState() => _WinMagnifierExampleState();
}

class _WinMagnifierExampleState extends State<WinMagnifierExample> {
  bool active = true;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      WinSwitch(
        label: 'Magnifier',
        value: active,
        onChanged: (v) => setState(() => active = v),
      ),
      WinMagnifier(
        enabled: active,
        lensSize: const .new(148, 60),
        highlightPointer: true,
        child: const Padding(
          padding: .all(18),
          child: WinTextBlock('ABCDEFG 0123456789', style: .new(fontSize: 11)),
        ),
      ),
    ],
  );
}
