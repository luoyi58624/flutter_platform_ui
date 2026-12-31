import 'package:core_widgets/cores.dart'
    show Div, EditableDocument, FlatDocument, editableDiff;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Inspect line offsets and apply a minimal patch.
@Preview(
  name: 'Inspect line offsets and apply a minimal patch',
  group: 'Editable',
  size: .new(640, 392),
)
Widget editDocument() => const CoreExample(child: _Document());

class _Document extends HookWidget {
  const _Document();

  @override
  Widget build(BuildContext context) {
    // #region usage
    const original = 'One\nTwo\nThree';
    const revised = 'One\n2\n2.5\nThree';
    final EditableDocument doc = useMemoized(() => FlatDocument(original));
    final line = useState(0);
    final log = useState('Offsets are zero-based');

    void patch(String next) {
      final diff = editableDiff(doc.text, next);
      final removed = doc.slice(diff.start, diff.end);
      final insertedBreaks = doc.replace(
        diff.start,
        diff.end,
        diff.text,
        firstLine: doc.lineAtOffset(diff.start),
        lastLine: doc.lineAtOffset(diff.end),
      );
      line.value = doc.breaksBefore(diff.start);
      log.value =
          '[${diff.start}, ${diff.end}) −${removed.length} +${diff.text.length} · LF +$insertedBreaks';
    }
    // #endregion usage

    // #region lines
    final current = line.value;
    final range = doc.lineRange(current);
    final nextBreak = current < doc.breakCount
        ? doc.offsetOfBreak(current)
        : null;
    return DemoPanel(
      status:
          '${log.value}\nLine $current: [${range.start}, ${range.end}) · LF ${nextBreak ?? "none"}',
      commands: {
        'Next line': () => line.value = (current + 1) % doc.lineCount,
        doc.text == original ? 'Patch' : 'Restore': () =>
            patch(doc.text == original ? revised : original),
        'Export': () {
          final sink = StringBuffer();
          doc.writeTo(sink);
          log.value = 'Exported ${sink.length} units · ${doc.lineCount} lines';
        },
      },
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          for (var i = 0; i < doc.lineCount; i++)
            Div(
              style: .new(
                padding: const .all(7),
                bgColor: .new(i == current ? 0xffd4efe8 : 0xfff0f4fb),
              ),
              child: '$i     ${doc.lineText(i)}',
            ),
        ],
      ),
    );
    // #endregion lines
  }
}
