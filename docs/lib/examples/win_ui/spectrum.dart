import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Switch between a color box and ring.
@Preview(
  name: 'Switch between a color box and ring',
  group: 'Windows',
  size: .new(640, 350),
)
Widget winSpectrum() => const WinStartExample(child: WinSpectrumExample());

/// Switch between a color box and ring.
class const WinSpectrumExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final color = useState<HSVColor>(const .fromAHSV(1, 195, .7, .9));
    final ring = useState(false);

    return SizedBox(
      width: 240,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Switch(
            label: 'Ring',
            value: ring.value,
            onChanged: (v) => ring.value = v,
          ),
          // #region usage
          SizedBox(
            height: 166,
            child: WinColorSpectrum(
              value: color.value,
              onChanged: (v) => color.value = v,

              shape: ring.value ? .ring : .box,
              semanticLabel: 'Hue and saturation',
            ),
          ),
          // #endregion usage
          // #region color
          Text(
            color.value.toColor().toHex().toUpperCase(),
            style: .new(
              color: color.value.toColor(),
              fontSize: 18,
              fontWeight: .w700,
            ),
          ),
          // #endregion color
        ],
      ),
    );
  }
}
