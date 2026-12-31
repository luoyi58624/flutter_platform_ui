import 'package:core_widgets/cores.dart'
    show Div, DocsSelection, Scroll, TokenExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:ios_ui/ios_ui.dart';

/// Long press a word, then choose Caps. The footer is read-only.
@Preview(name: 'Edit a note', group: 'iOS', size: .new(418, 406))
Widget iosTextSelection() {
  // #region usage
  return CupertinoApp(
    initialRoute: '/',
    version: .ios26,
    theme: .new(
      selectionStyle: CupertinoSelectionStyle(
        additionalActions: (_, selection) {
          final word = selection.selectedText;
          return [
            if (word != null && selection.canReplace)
              .new(
                child: 'Caps',
                onPressed: () => selection.replace(word.toUpperCase()),
              ),
          ];
        },
      ),
    ),
    home: const CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: 'Note'),
      child: _Note(),
    ),
  );
  // #endregion usage
}

void main() => runApp(iosTextSelection());

class _Note extends StatelessWidget {
  const _Note();

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 460,
      child: Scroll(
        padding: const .fromLTRB(16, 16, 16, 24),
        spacing: 12,
        children: [
          const Div(
            style: .new(fontSize: 25, fontWeight: .w700),
            child: 'Friday',
          ),
          const CupertinoTextField.textarea(
            value: 'Meet at the marina at sunset.\nBring the camera and a warm coat.',
            rows: 4,
          ),
          DocsSelection(
            child: Div(
              style: .new(
                fontSize: 14,
                color: Div.of(context).textColor.withValues(alpha: .65),
              ),
              child: 'Select a word in the note and choose Caps. This hint is read-only.',
            ),
          ),
        ],
      ),
    ),
  );
}
