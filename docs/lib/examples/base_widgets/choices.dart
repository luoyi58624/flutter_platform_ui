import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, Tag;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../cores/start.dart' show CoreExample;

/// Radio, checkbox and toggle tag.
@Preview(
  name: 'Radio, checkbox and toggle tag',
  group: 'Base widgets',
  size: .new(640, 198),
)
Widget baseChoices() => const CoreExample(child: BaseChoicesExample());

/// Radio, checkbox and toggle tag.
class const BaseChoicesExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return const Wrap(
      alignment: .center,
      crossAxisAlignment: .center,
      spacing: 24,
      runSpacing: 12,
      children: [
        Radio.toggle(label: 'Express', value: true),
        Checkbox.toggle(label: 'Gift', value: true),
        Tag.toggle(label: 'Priority'),
      ],
    );
    // #endregion usage
  }
}
