import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;
import 'package:win_ui/win_ui.dart';

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show WinStartExample;

/// Inspect saved runs and share undo across text and format commands.
@Preview(
  name: 'Inspect rich text runs and undo',
  group: 'Windows',
  size: .new(640, 462),
)
Widget winRichRuns() => const WinStartExample(child: _Runs());

class _Runs extends HookWidget {
  const _Runs();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final editor = useMemoized(GlobalKey<WinRichEditBoxState>.new);
    final wrap = useState(true);
    final report = useState('');
    final field = WinRichEditBox(
      key: editor,
      value: 'Review this draft.\nChoose a word and format the selection.',
      style: .new(softWrap: wrap.value),
      fixedScrollbars: true,
      initialRuns: const [
        .new(0, 6, .new(bold: true, color: .new(0xff175ab6))),
        .new(12, 17, .new(italic: true, underline: true)),
      ],
      onFormattingChanged: () {
        final state = editor.currentState;
        if (state == null) return;
        final bold = state.currentFormat.has(.bold);
        report.value =
            '${state.runs.length} runs · bold $bold · undo ${state.canUndo}';
      },
    );
    // #endregion usage

    // #region commands
    WinRichEditBoxState state() => editor.currentState!;
    return DemoPanel(
      commands: {
        'All': () => state().selectAll(),
        'Strike': () => state().toggle(.strikeThrough),
        'Accent': () => state().formatSelection(
          (style) => style
              .withColor(const .new(0xff9b3415))
              .withFont(style.family, 18)
              .withEffect(.bold, true),
        ),
        'Clear style': () => state().clearFormat(),
        'Undo': () => state().undo(),
        'Redo': () => state().redo(),
        wrap.value ? 'Long' : 'Wrap': () => wrap.value = !wrap.value,
      },
      status: report.value,
      child: SizedBox(height: 156, child: field),
    );
    // #endregion commands
  }
}
