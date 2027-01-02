import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart' show Div, SelectionArea, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useValueNotifier;
import 'package:ios_ui/ios_ui.dart';

/// The note preview adds a Caps action to its selection menu.
final noteComponents = IosComponents(
  version: .ios26,
  selectionStyle: IosSelectionStyle(
    additionalActions: (_, selection) {
      final word = selection.selectedText;
      return [
        if (word != null && selection.canReplace)
          .new(
            title: 'Caps',
            onPressed: () => selection.replace(word.toUpperCase()),
          ),
      ];
    },
  ),
);

/// Long press a word, then choose Caps. The footer is read-only.
@Preview(name: 'Edit a note', group: 'iOS', size: .new(418, 406))
Widget iosTextSelection() {
  // #region usage
  return IosApp(
    initialRoute: '/',
    home: const Scaffold(
      appBar: AppBar.buildToolbar(title: 'Note'),
      body: _Note(),
    ),
  );
  // #endregion usage
}

void main() {
  Components.instance = noteComponents;
  runApp(App(child: iosTextSelection()));
}

class _Note extends HookWidget {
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
          Input.textarea(
            modelValue: useValueNotifier(
              'Meet at the marina at sunset.\nBring the camera and a warm coat.',
            ),
            minLine: 4,
            maxLine: 4,
          ),
          SelectionArea(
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
