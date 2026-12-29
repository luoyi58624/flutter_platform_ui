import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Select a swatch or edit a custom color.
class WinColorExample extends StatefulWidget {
  const WinColorExample({super.key});

  @override
  State<WinColorExample> createState() => _WinColorExampleState();
}

class _WinColorExampleState extends State<WinColorExample> {
  Color color = const .new(0xff0078d4);

  Future<void> customize() async {
    final picked = await WinColorPicker.show(
      context,
      initial: color,
      title: 'Custom color',
      accept: 'Apply',
      cancel: 'Cancel',
    );
    if (mounted && picked != null) setState(() => color = picked);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      WinColorPalette(
        value: color,
        columns: 4,
        size: 36,
        colors: const [
          .new(0xff0078d4),
          .new(0xff744da9),
          .new(0xff107c10),
          .new(0xffca5010),
        ],
        onChanged: (v) => setState(() => color = v),
      ),
      Div(style: .new(bgColor: color, width: 152, height: 30)),
      Text(WinColorPalette.hex(color)),
      WinHyperlink('Custom...', onPressed: customize),
    ],
  );
}
