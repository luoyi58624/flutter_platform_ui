import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Borders, gradients and shadows.
@Preview(
  name: 'Borders, gradients and shadows',
  group: 'Div',
  size: .new(640, 216),
)
Widget divPaint() => const PaintExample();

/// Compare borders, gradients and shadows.
class PaintExample extends StatelessWidget {
  const PaintExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['Dash', 'Blend', 'Shade'], (index) {
        return Div(
          style: .new(
            padding: const .symmetric(horizontal: 36, vertical: 20),
            borderRadius: .circular(16),
            bgColor: const .new(0xffeff4ff),
            color: const .new(0xff303c6b),
            fontWeight: .w600,
            border: index == 0
                ? const .all(
                    borderColor: .new(0xff5664ad),
                    borderWidth: 2,
                    borderStyle: .dashed,
                  )
                : null,
            gradient: index == 1
                ? const LinearGradient(
                    angle: 110,
                    colors: [.new(0xffbcebe6), .new(0xffd8ceff)],
                  )
                : null,
            boxShadow: index == 2
                ? const [
                    BoxShadow(
                      color: .new(0x525666ab),
                      offset: .new(0, 7),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          child: 'Weekend pass',
        );
      });
}
