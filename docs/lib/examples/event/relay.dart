import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Share a drag.
@Preview(name: 'Share a drag', group: 'EventEngin', size: .new(640, 232))
Widget eventRelay() => const RelayExample();

/// Consume up to 100 logical pixels and pass the rest on.
class RelayExample extends HookWidget {
  const RelayExample({super.key});

  @override
  Widget build(BuildContext context) {
    final inner = useState<double>(0);
    final outer = useState<double>(0);

    // #region delta
    double advance(DragEventDetails e, double value) {
      final wanted = e
          .remainingPrimaryDelta(.horizontal)
          .clamp(-value, 100 - value);
      return value + e.consumePrimaryDelta(.horizontal, wanted);
    }
    // #endregion delta

    // #region usage
    return Center(
      child: Div(
        event: .new(
          onHorizontalDragUpdate: (e) => outer.value = advance(e, outer.value),
        ),
        child: Div(
          event: .new(
            cursor: SystemMouseCursors.resizeLeftRight,
            onHorizontalDragUpdate: (e) =>
                inner.value = advance(e, inner.value),
          ),
          style: .new(
            padding: const .all(18),
            bgColor: const .new(0xfff0f2f7),
            color: const .new(0xff303c58),
            borderRadius: .circular(16),
          ),
          child: Column(
            mainAxisSize: .min,
            children: [
              const Div(child: '<   Drag sideways   >'),
              const SizedBox(height: 16),
              Meter(
                title: 'Inner',
                value: inner.value,
                color: const .new(0xff087568),
              ),
              const SizedBox(height: 8),
              Meter(
                title: 'Outer',
                value: outer.value,
                color: const .new(0xff6952c4),
              ),
            ],
          ),
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Show how much of the horizontal drag each level consumed.
class const Meter({
  super.key,
  required final String title,
  required final double value,
  required final Color color,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    children: [
      Div(style: const .new(width: 48), child: title),
      SizedBox(
        width: 100,
        child: Div(
          style: const .new(bgColor: .new(0x16000000), alignment: .centerLeft),
          child: Div(
            style: .new(width: value, height: 8, bgColor: color),
          ),
        ),
      ),
      Div(
        style: const .new(width: 42, textAlign: .end),
        child: value.round(),
      ),
    ],
  );
}
// #endregion implementation
