import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Export settings.
@Preview(name: 'Export settings', group: 'Windows', size: .new(640, 332))
Widget winFields() => const WinStartExample(child: WinFieldsExample());

/// Choose a file name, format and quality.
class WinFieldsExample extends HookWidget {
  const WinFieldsExample({super.key});

  @override
  Widget build(BuildContext context) {
    final name = useState('Cover');
    final format = useState('jpg');
    final quality = useState<num?>(85);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        // #region usage
        Input(
          value: name.value,
          placeholder: 'Name',
          themeData: WinInputThemeData(clearable: true),
          onChanged: (v) => name.value = v,
        ),
        // #endregion usage
        // #region combo
        WinComboBox<String>(
          value: format.value,
          options: const [
            .new(value: 'jpg'),
            .new(value: 'webp'),
          ],
          onChanged: (v) {
            if (v != null) format.value = v;
          },
        ),
        // #endregion combo
        // #region number
        InputNumber(
          value: quality.value,
          min: 1,
          max: 100,
          precision: 0,
          step: 5,
          unit: '%',
          onChanged: (v) => quality.value = v,
        ),
        // #endregion number
        Text(
          name.value.isEmpty || quality.value == null
              ? 'Missing options'
              : '${name.value}.${format.value} · ${quality.value}%',
          style: const .new(maxLines: 1, textOverflow: .ellipsis),
        ),
      ],
    );
  }
}
