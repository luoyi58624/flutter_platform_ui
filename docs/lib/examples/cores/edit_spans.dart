import 'package:core_widgets/cores.dart' show Editable, EditableSpanBuilder;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Highlight tokens without rewriting text.
@Preview(
  name: 'Highlight tokens without rewriting text',
  group: 'Editable',
  size: .new(640, 316),
)
Widget editSpans() => const CoreExample(child: _Spans());

class _Spans extends HookWidget {
  const _Spans();

  // #region usage
  /// Keep both gaps and matches so every text offset stays valid.
  static EditableSpanBuilder _highlighter(RegExp token) =>
      ({
        required line,
        required text,
        required style,
        required start,
        required composing,
      }) {
        if (composing.isValid) return TextSpan(text: text, style: style);
        final spans = <InlineSpan>[];
        var cursor = 0;
        for (final match in token.allMatches(text)) {
          if (match.start > cursor) {
            spans.add(TextSpan(text: text.substring(cursor, match.start)));
          }
          final label = match[0]!;
          spans.add(
            TextSpan(
              text: label,
              style: style.copyWith(
                fontWeight: .w700,
                color: .new(switch (label) {
                  'TODO' => 0xffa34318,
                  'DONE' => 0xff087565,
                  _ => 0xff5147be,
                }),
              ),
            ),
          );
          cursor = match.end;
        }
        spans.add(TextSpan(text: text.substring(cursor)));
        return TextSpan(style: style, children: spans);
      };
  // #endregion usage

  @override
  Widget build(BuildContext context) {
    final highlight = useState(true);
    final paintLine = useMemoized(
      () => _highlighter(RegExp(r'TODO|DONE|#[0-9]+')),
    );
    return DemoPanel(
      commands: {
        highlight.value ? 'Plain text' : 'Highlight': () =>
            highlight.value = !highlight.value,
      },
      status: 'Try TODO, DONE and #42',
      child: Editable(
        initialText: 'TODO Publish #27\nDONE Review #8',
        minLine: 4,
        maxLine: 5,
        spanBuilder: highlight.value ? paintLine : null,
        style: const .new(padding: .all(12), bgColor: .new(0xfff1f4fc)),
      ),
    );
  }
}
