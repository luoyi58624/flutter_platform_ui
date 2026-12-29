import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Format the selection in a rich text editor.
class const WinRichExample({super.key}) extends StatefulWidget {
  @override
  State<WinRichExample> createState() => _WinRichExampleState();
}

class _WinRichExampleState extends State<WinRichExample> {
  final editor = GlobalKey<WinRichEditBoxState>();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 10,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          WinButton(
            onTap: (_) => editor.currentState!.selectAll(),
            child: 'All',
          ),
          for (final (label, effect) in <(String, WinTextEffect)>[
            ('B', .bold),
            ('I', .italic),
            ('U', .underline),
          ])
            WinButton(
              onTap: (_) => editor.currentState!.toggle(effect),
              child: label,
            ),
        ],
      ),
      SizedBox(
        height: 124,
        child: WinRichEditBox(
          key: editor,
          value: 'Select a word or press All.\nTry bold and underline.',
        ),
      ),
    ],
  );
}
