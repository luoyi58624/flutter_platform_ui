import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Custom dialog footer and return values.
class const M2DialogExample({super.key}) extends StatefulWidget {
  @override
  State<M2DialogExample> createState() => _M2DialogExampleState();
}

class _M2DialogExampleState extends State<M2DialogExample> {
  String size = 'Medium';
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
                selected: label == size,
                onTap: (_) => Navigator.pop(panel, label),
              ),
          ],
        ),
      ),
    );
    if (mounted && next != null) setState(() => size = next);
  }

  @override
  Widget build(BuildContext context) => M2Button(
    variant: .outline,
    type: .primary,
    onTap: (_) => choose(),
    child: 'Size: $size',
  );
}
