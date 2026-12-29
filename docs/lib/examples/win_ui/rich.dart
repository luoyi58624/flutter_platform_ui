import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// Format the selection in a rich text editor.
@Preview(
  name: 'Format the selection in a rich text editor',
  group: 'Windows',
  size: .new(640, 300),
)
Widget winRich() => const WinStartExample(child: WinRichExample());

/// Format the selection in a rich text editor.
class const WinRichExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<WinRichEditBoxState>.new);

    return Column(
      mainAxisSize: .min,
      spacing: 10,
      children: [
        FormatBar(editor: editor),
        SizedBox(
          height: 124,
          child: WinRichEditBox(
            key: editor,
            value: 'Select a word or press All.\nTry bold and underline.',
          ),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Apply each command to the active selection.
class const FormatBar({
  super.key,
  required final GlobalKey<WinRichEditBoxState> editor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      WinButton(onTap: (_) => editor.currentState!.selectAll(), child: 'All'),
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
  );
}
// #endregion implementation
