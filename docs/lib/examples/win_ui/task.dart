import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Commands and verification.
@Preview(
  name: 'Commands and verification',
  group: 'Windows',
  size: .new(640, 420),
)
Widget winTask() => const WinStartExample(child: WinTaskExample());

/// Read the chosen action and checkbox in one result.
class const WinTaskExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region implementation
    final result = useState('No action');
    final remember = useState(false);

    Future<void> resolve() async {
      final choice = await WinTaskDialog<String>(
        title: 'Copy',
        message: 'Plan.txt already exists.',
        links: const [
          .new('Replace', 'Replace file', note: 'Use the new version'),
          .new('Keep', 'Keep both', note: 'Create Plan (2).txt'),
        ],
        buttons: const [.new('Skip', 'Skip')],
        verification: 'Remember',
        initiallyChecked: remember.value,
        details: const Text('From: USB'),
        expandLabel: 'Details',
        collapseLabel: 'Less',
      ).show(context);
      if (choice == null || !context.mounted) return;

      remember.value = choice.checked;
      result.value = choice.value;
    }
    // #endregion implementation

    // #region usage
    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinButton(primary: true, onTap: (_) => resolve(), child: 'Copy file'),
        Text(remember.value ? '${result.value} (saved)' : result.value),
      ],
    );
    // #endregion usage
  }
}
