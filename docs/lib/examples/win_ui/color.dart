import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Palette and custom colors.
@Preview(
  name: 'Palette and custom colors',
  group: 'Windows',
  size: .new(640, 514),
)
Widget winColor() => const WinStartExample(child: WinColorExample());

/// Select a swatch or edit a custom color.
class WinColorExample extends HookWidget {
  const WinColorExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region implementation
    final color = useState<Color>(const .new(0xff0078d4));

    Future<void> customize() async {
      final picked = await WinColorPicker.show(
        context,
        initial: color.value,
        title: 'Custom color',
        accept: 'Apply',
        cancel: 'Cancel',
      );
      if (context.mounted && picked != null) color.value = picked;
    }
    // #endregion implementation

    // #region usage
    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        WinColorPalette(
          value: color.value,
          columns: 4,
          size: 36,
          colors: const [
            .new(0xff0078d4),
            .new(0xff744da9),
            .new(0xff107c10),
            .new(0xffca5010),
          ],
          onChanged: (v) => color.value = v,
        ),
        Div(style: .new(bgColor: color.value, width: 152, height: 30)),
        Text(color.value.toHex().toUpperCase()),
        WinHyperlink('Custom...', onPressed: customize),
      ],
    );
    // #endregion usage
  }
}
