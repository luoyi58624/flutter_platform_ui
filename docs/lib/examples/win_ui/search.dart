import 'package:core_widgets/cores.dart' show SelectionArea, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Search and command line.
@Preview(
  name: 'Search and command line',
  group: 'Windows',
  size: .new(640, 358),
)
Widget winSearch() => const WinStartExample(child: WinSearchExample());

/// Combine search suggestions and command completion.
class WinSearchExample extends HookWidget {
  const WinSearchExample({super.key});
  static const files = ['Plan.txt', 'Plans.pdf', 'Cover.png'];

  @override
  Widget build(BuildContext context) {
    final result = useState('No selection');

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region usage
        WinSearchBox<String>(
          placeholder: 'Type Plan',
          suggestions: (query) => [
            for (final file in files)
              if (file.contains(query)) .new(value: file),
          ],
          onSelected: (v) => result.value = v,
          onSubmitted: (v) => result.value = v,
        ),
        // #endregion usage
        SelectionArea(child: Text(result.value)),
        // #region command
        WinCommandLine(
          prompt: 'Find > ',
          complete: (v) => files.where((file) => file.startsWith(v)),
          onCommand: (v) =>
              result.value = files.contains(v) ? v : 'File not found',
        ),
        // #endregion command
      ],
    );
  }
}
