import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Custom dialog footer and return values.
@Preview(
  name: 'Custom dialog footer and return values',
  group: 'Material 2',
  size: .new(640, 352),
)
Widget m2Dialog() => const AndroidStartExample(child: AndroidDialogExample());

/// Custom dialog footer and return values.
class const AndroidDialogExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final size = useState('Medium');

    Future<void> choose() async {
      final next = await AndroidDialog.show<String>(
        context,
        builder: (_) => SizeDialog(selected: size.value),
      );
      if (context.mounted && next != null) size.value = next;
    }

    return AndroidButton(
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
  Widget build(BuildContext context) => AndroidDialog(
    title: 'Text size',
    style: .new(borderRadius: .circular(16)),
    footer: AndroidButton(
      variant: .text,
      onTap: (_) => Navigator.pop(context),
      child: 'Cancel',
    ),
    child: Column(
      mainAxisSize: .min,
      children: [
        for (final label in ['Small', 'Medium', 'Large'])
          AndroidListTile(
            title: label,
            selected: label == selected,
            onTap: (_) => Navigator.pop(context, label),
          ),
      ],
    ),
  );
}
// #endregion implementation
