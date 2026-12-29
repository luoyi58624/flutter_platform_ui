import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Consume up to 100 logical pixels and pass the rest on.
class RelayExample extends HookWidget {
  const RelayExample({super.key});

  @override
  Widget build(BuildContext context) {
    final inner = useState<double>(0);
    final outer = useState<double>(0);

    double advance(DragEventDetails e, double value) {
      final wanted = e
          .remainingPrimaryDelta(.horizontal)
          .clamp(-value, 100 - value);
      return value + e.consumePrimaryDelta(.horizontal, wanted);
    }

    Widget meter(String title, double value, Color color) => Row(
      mainAxisSize: .min,
      children: [
        Div(style: const .new(width: 48), child: title),
        SizedBox(
          width: 100,
          child: Div(
            style: const .new(
              bgColor: .new(0x16000000),
              alignment: .centerLeft,
            ),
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
              meter('Inner', inner.value, const .new(0xff087568)),
              const SizedBox(height: 8),
              meter('Outer', outer.value, const .new(0xff6952c4)),
            ],
          ),
        ),
      ),
    );
  }
}
