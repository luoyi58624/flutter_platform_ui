import 'package:core_widgets/base_widgets.dart' show Select;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Plain single choice.
@Preview(
  name: 'Plain single choice',
  group: 'Base widgets',
  size: .new(640, 262),
)
Widget baseSelect() => const CoreExample(child: BaseSelectExample());

/// Plain single choice.
class const BaseSelectExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final city = useState('Bath');

    return SizedBox(
      width: 188,
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Select<String>(
            value: city.value,
            optionStyle: const .new(minHeight: 36),
            options: const [
              .new(value: 'Bath'),
              .new(value: 'York'),
              .new(value: 'Ely', disabled: true),
            ],
            onChanged: (v) => city.value = v!,
          ),
          Div(child: 'To: ${city.value}'),
        ],
      ),
    );
    // #endregion usage
  }
}
