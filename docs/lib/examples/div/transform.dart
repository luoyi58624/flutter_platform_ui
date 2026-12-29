import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Transform origin.
@Preview(name: 'Transform origin', group: 'Div', size: .new(640, 226))
Widget divTransform() => const TransformExample();

/// Rotate one ticket around different anchors.
class TransformExample extends StatelessWidget {
  const TransformExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['Flat', 'Center', 'Left'], (index) {
        return Div(
          style: .new(
            width: 152,
            height: 54,
            alignment: .center,
            borderRadius: .circular(12),
            color: const .new(0xff663c15),
            bgColor: const .new(0xffffda91),
            transform: .rotate(index == 0 ? 0 : -0.23),
            transformOrigin: index == 2 ? .centerLeft : .center,
          ),
          child: 'A  /  12  /  6',
        );
      });
}
