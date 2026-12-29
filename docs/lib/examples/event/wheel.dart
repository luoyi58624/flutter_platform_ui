import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;

/// Leave unused wheel motion for the parent at either end.
class WheelExample extends StatefulWidget {
  const WheelExample({super.key});

  @override
  State<WheelExample> createState() => _WheelExampleState();
}

class _WheelExampleState extends State<WheelExample> {
  double offset = 500;

  @override
  Widget build(BuildContext context) => Center(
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
            dy.clamp(-offset, 1000 - offset),
          );
          if (used != 0) setState(() => offset += used);
        },
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Div(child: 'Scroll here  ·  ${(offset / 10).round()}%'),
          Div(
            style: const .new(
              width: 200,
              alignment: .centerLeft,
              bgColor: .new(0xffbee2d8),
            ),
            child: Div(
              style: .new(
                width: offset / 5,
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
