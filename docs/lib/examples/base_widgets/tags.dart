import 'package:core_widgets/base_widgets.dart' show Checkbox, Tag, TagGroup;
import 'package:core_widgets/cores.dart' show Div;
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

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        SelectAll(
          selectedCount: visible.value.length,
          total: names.length,
          onChanged: (all) => visible.value = all ? names : [],
        ),
        RemovableTags(
          options: names,
          values: visible.value,
          onChanged: (values) => visible.value = values,
        ),
        Div(child: '${visible.value.length} / ${names.length}'),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Represent partial selection with the mixed checkbox state.
class const SelectAll({
  super.key,
  required final int selectedCount,
  required final int total,
  required final ValueChanged<bool> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Checkbox(
    grouped: true,
    value: selectedCount == total,
    indeterminate: selectedCount > 0 && selectedCount < total,
    onChanged: onChanged,
    builder: (_, value) => Div(
      child: value == null
          ? '[-] Some'
          : value
          ? '[x] All'
          : '[ ] All',
    ),
  );
}

/// Keep all tag definitions so removed options can be restored.
class const RemovableTags({
  super.key,
  required final List<String> options,
  required final List<String> values,
  required final ValueChanged<List<String>> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TagGroup<String>.closable(
    value: values,
    onChanged: onChanged,
    children: [
      for (final name in options)
        Tag(
          label: name,
          closeIcon: const Div(child: ' x'),
          style: .new(
            padding: const .all(8),
            bgColor: const .new(0xffffefda),
            color: const .new(0xff86431c),
            borderRadius: .circular(8),
          ),
        ),
    ],
  );
}
// #endregion implementation
