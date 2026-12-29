import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Custom dialog footer and return values.
@Preview(
  name: 'Custom dialog footer and return values',
  group: 'Material 2',
  size: .new(640, 352),
)
Widget m2Dialog() => const M2StartExample(child: M2DialogExample());

/// Custom dialog footer and return values.
class const M2DialogExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final size = useState('Medium');

    Future<void> choose() async {
      final next = await M2Dialog.show<String>(
        context,
        builder: (_) => SizeDialog(selected: size.value),
      );
      if (context.mounted && next != null) size.value = next;
    }

    return M2Button(
      variant: .outline,
      type: .primary,
      onTap: (_) => choose(),
      child: 'Size: ${size.value}',
    );
    // #endregion usage
  }
}

// #region implementation
/// Return a size from a row, or dismiss without a value.
class const SizeDialog({super.key, required final String selected})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Dialog(
    title: 'Text size',
    style: .new(borderRadius: .circular(16)),
    footer: M2Button(
      variant: .text,
      onTap: (_) => Navigator.pop(context),
      child: 'Cancel',
    ),
    child: Column(
      mainAxisSize: .min,
      children: [
        for (final label in ['Small', 'Medium', 'Large'])
          M2ListTile(
            title: label,
            selected: label == selected,
            onTap: (_) => Navigator.pop(context, label),
          ),
      ],
    ),
  );
}
// #endregion implementation
