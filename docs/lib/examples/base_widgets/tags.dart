import 'package:core_widgets/base_widgets.dart' show Checkbox, Tag, TagGroup;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Removable tags and a mixed checkbox.
@Preview(
  name: 'Removable tags and a mixed checkbox',
  group: 'Base widgets',
  size: .new(640, 224),
)
Widget baseTags() => const CoreExample(child: BaseTagsExample());

/// Removable tags and a mixed checkbox.
class const BaseTagsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const names = ['A', 'B', 'C'];
    final visible = useState<List<String>>(names);
    final count = visible.value.length;

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        Checkbox.toggle(
          label: 'Select all ($count / ${names.length})',
          grouped: true,
          value: count == names.length,
          indeterminate: count > 0 && count < names.length,
          onChanged: (all) => visible.value = all ? names : [],
        ),
        TagGroup<String>.closable(
          modelValue: visible,
          children: [for (final name in names) Tag(label: name)],
        ),
      ],
    );
    // #endregion usage
  }
}
