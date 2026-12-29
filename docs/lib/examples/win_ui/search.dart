import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Combine search suggestions and command completion.
class WinSearchExample extends StatefulWidget {
  const WinSearchExample({super.key});

  @override
  State<WinSearchExample> createState() => _WinSearchExampleState();
}

class _WinSearchExampleState extends State<WinSearchExample> {
  static const files = ['Plan.txt', 'Plans.pdf', 'Cover.png'];
  String result = 'No selection';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      WinSearchBox<String>(
        placeholder: 'Type Plan',
        suggestions: (query) => [
          for (final file in files)
            if (file.contains(query)) .new(value: file),
        ],
        onSelected: (v) => setState(() => result = v),
        onSubmitted: (v) => setState(() => result = v),
      ),
      WinTextBlock(result, selectable: true),
      WinCommandLine(
        prompt: 'Find > ',
        complete: (v) => files.where((file) => file.startsWith(v)),
        onCommand: (v) =>
            setState(() => result = files.contains(v) ? v : 'File not found'),
      ),
    ],
  );
}
