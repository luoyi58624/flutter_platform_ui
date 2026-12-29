import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Switch between a color box and ring.
class const WinSpectrumExample({super.key}) extends StatefulWidget {
  @override
  State<WinSpectrumExample> createState() => _WinSpectrumExampleState();
}

class _WinSpectrumExampleState extends State<WinSpectrumExample> {
  HSVColor color = const .fromAHSV(1, 195, .7, .9);
  bool ring = false;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        WinSwitch(
          label: 'Ring',
          value: ring,
          onChanged: (v) => setState(() => ring = v),
        ),
        WinColorSpectrum(
          value: color,
          onChanged: (v) => setState(() => color = v),
          height: 166,
          shape: ring ? .ring : .box,
          semanticLabel: 'Hue and saturation',
        ),
        WinTextBlock(
          WinColorPalette.hex(color.toColor()),
          style: .new(color: color.toColor(), fontSize: 18, fontWeight: .w700),
        ),
      ],
    ),
  );
}
