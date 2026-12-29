import 'package:core_widgets/cores.dart'
    show ClampScrollPhysics, Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

import '../demo_panel.dart' show DemoPanel;
import 'start.dart' show CoreExample;

/// Measure lines, ranges and caret positions.
@Preview(
  name: 'Measure lines, ranges and caret positions',
  group: 'Editable',
  size: .new(640, 392),
)
Widget editGeometry() => const CoreExample(child: _Geometry());

class _Geometry extends HookWidget {
  const _Geometry();

  @override
  Widget build(BuildContext context) {
    final editor = useMemoized(GlobalKey<EditableState>.new);
    final wrap = useState(true);
    final bars = useState(true);
    final report = useState('Select text and measure the layout');

    // #region usage
    void measure() {
      final s = editor.currentState!;
      final range = s.selection;
      final rect = s.rectAtOffset(
        range.extentOffset,
        affinity: range.affinity,
        global: true,
      );
      if (rect == null) {
        report.value = 'Not laid out. Reveal the caret first.';
        return;
      }
      final hit = s.positionAtGlobal(rect.center);
      final boxes = s.rectsForRange(range);
      final pitch = s.linePitch.value;
      final y = s.caretGeometry.value?.top.round();
      report.value =
          'Offset ${range.extentOffset} → ${hit.offset} · boxes ${boxes.length}\nPitch ${pitch.toStringAsFixed(1)} · caret Y ${y ?? "—"}';
    }
    // #endregion usage

    // #region viewport
    return DemoPanel(
      commands: {
        'All': () => editor.currentState!.selectAll(),
        'Measure': measure,
        'Reveal': () async {
          final state = editor.currentState!;
          if (await state.revealCaret() && context.mounted) measure();
        },
        'Line 12': () => editor.currentState!.revealLine(11),
        wrap.value ? 'Long' : 'Wrap': () => wrap.value = !wrap.value,
        'Bars': () => bars.value = !bars.value,
      },
      status: report.value,
      child: SizedBox(
        height: 140,
        child: Editable(
          key: editor,
          initialText: [
            for (var i = 1; i <= 24; i++)
              '$i   A line that can wrap across the viewport.',
          ].join('\n'),
          softWrap: wrap.value,
          scrollbars: bars.value,
          scrollPhysics: const ClampScrollPhysics(),
          cacheExtent: 64,
          semanticValueLimit: 256,
          retainSelectionOnBlur: true,
          style: const .new(padding: .all(10), bgColor: .new(0xfff0f4fb)),
        ),
      ),
    );
    // #endregion viewport
  }
}
