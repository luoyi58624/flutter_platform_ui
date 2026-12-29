import 'package:core_widgets/base_widgets.dart' show ButtonGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Commands and single selection.
@Preview(
  name: 'Commands and single selection',
  group: 'Base widgets',
  size: .new(640, 212),
)
Widget baseButtonGroup() => const CoreExample(child: BaseButtonGroupExample());

/// Commands and single selection.
class const BaseButtonGroupExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final align = useState('Left');
    final size = useState(16);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        ButtonGroup<int>(
          items: [
            for (final n in [14, 18, 22])
              .new(value: n, child: '  $n  ', onPressed: () => size.value = n),
          ],
        ),
        // #endregion usage
        // #region selection
        ButtonGroup<String>.single(
          value: align.value,
          onChanged: (v) => align.value = v!,
          items: [
            for (final label in ['Left', 'Center', 'Right'])
              .new(value: label, child: '  $label  '),
          ],
        ),
        // #endregion selection
        Div(
          style: .new(
            width: 206,
            alignment: align.value == 'Left'
                ? .centerLeft
                : align.value == 'Right'
                ? .centerRight
                : .center,
            fontSize: size.value.toDouble(),
          ),
          child: '${align.value} / ${size.value}',
        ),
      ],
    );
  }
}
