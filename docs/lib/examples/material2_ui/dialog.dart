import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Custom dialog footer and return values.
class const M2DialogExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final size = useState('Medium');

    Future<void> choose() async {
      final next = await M2Dialog.show<String>(
        context,
        builder: (panel) => M2Dialog(
          title: 'Text size',
          themeData: const .new(rounded: 16),
          footer: M2Button(
            variant: .text,
            onTap: (_) => Navigator.pop(panel),
            child: 'Cancel',
          ),
          child: Column(
            mainAxisSize: .min,
            children: [
              for (final label in ['Small', 'Medium', 'Large'])
                M2ListTile(
                  title: label,
                  selected: label == size.value,
                  onTap: (_) => Navigator.pop(panel, label),
                ),
            ],
          ),
        ),
      );
      if (context.mounted && next != null) size.value = next;
    }

    return M2Button(
      variant: .outline,
      type: .primary,
      onTap: (_) => choose(),
      child: 'Size: ${size.value}',
    );
  }
}
