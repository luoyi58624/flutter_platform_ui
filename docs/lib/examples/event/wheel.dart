import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widget_previews.dart' show Preview;

/// Wheel input.
@Preview(name: 'Wheel input', group: 'EventEngin', size: .new(640, 164))
Widget eventWheel() => const WheelExample();

/// Leave unused wheel motion for the parent at either end.
class WheelExample extends HookWidget {
  const WheelExample({super.key});

  @override
  Widget build(BuildContext context) {
    final offset = useState<double>(500);

    return Center(
      child: Div(
        style: .new(
          width: 276,
          height: 118,
          alignment: .center,
          bgColor: const .new(0xffe2f3ee),
          color: const .new(0xff10564b),
          borderRadius: .circular(14),
        ),
        event: .new(
          onPointerSignal: (e) {
            if (e.originalEvent is! PointerScrollEvent) return;
            final dy = e.remainingPrimaryDelta(.vertical);
            final used = e.consumePrimaryDelta(
              .vertical,
              dy.clamp(-offset.value, 1000 - offset.value),
            );
            if (used != 0) offset.value += used;
          },
        ),
        child: Column(
          mainAxisSize: .min,
          spacing: 14,
          children: [
            Div(child: 'Scroll here  ·  ${(offset.value / 10).round()}%'),
            Div(
              style: const .new(
                width: 200,
                alignment: .centerLeft,
                bgColor: .new(0xffbee2d8),
              ),
              child: Div(
                style: .new(
                  width: offset.value / 5,
                  height: 10,
                  bgColor: const .new(0xff087565),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
