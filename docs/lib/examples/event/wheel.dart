import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;

/// 滚轮只改变可见范围内的进度。到达两端后，把多余的距离留给外层。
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
      style: Style(
        width: 276,
        height: 118,
        alignment: Alignment.center,
        bgColor: const Color(0xffe2f3ee),
        color: const Color(0xff10564b),
        borderRadius: BorderRadius.circular(14),
      ),
      event: Event(
        onPointerSignal: (e) {
          if (e.originalEvent is! PointerScrollEvent) return;
          const axis = Axis.vertical;
          final dy = e.remainingPrimaryDelta(axis);
          final used = e.consumePrimaryDelta(
            axis,
            dy.clamp(-offset, 1000 - offset),
          );
          if (used != 0) setState(() => offset += used);
        },
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: 14,
        children: [
          Div(child: '在这里滚动  ·  ${(offset / 10).round()}%'),
          Div(
            style: const Style(
              width: 200,
              alignment: Alignment.centerLeft,
              bgColor: Color(0xffbee2d8),
            ),
            child: Div(
              style: Style(
                width: offset / 5,
                height: 10,
                bgColor: const Color(0xff087565),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
