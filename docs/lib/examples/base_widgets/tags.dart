import 'package:core_widgets/base_widgets.dart' show Checkbox, Tag, TagGroup;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Removable tags and a mixed checkbox.
class const BaseTagsExample({super.key}) extends HookWidget {
  static const names = ['A', 'B', 'C'];

  @override
  Widget build(BuildContext context) {
    final visible = useState<List<String>>(names);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        Checkbox(
          grouped: true,
          value: visible.value.length == names.length,
          indeterminate:
              visible.value.isNotEmpty && visible.value.length < names.length,
          onChanged: (v) => visible.value = v ? names : [],
          builder: (_, value) => Div(
            child: value == null
                ? '[-] Some'
                : value
                ? '[x] All'
                : '[ ] All',
          ),
        ),
        TagGroup<String>.closable(
          value: visible.value,
          onChanged: (v) => visible.value = v,
          children: [
            for (final name in names)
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
        ),
        Div(child: '${visible.value.length} / 3'),
      ],
    );
  }
}
