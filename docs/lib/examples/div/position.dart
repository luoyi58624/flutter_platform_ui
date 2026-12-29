import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Alignment.
@Preview(name: 'Alignment', group: 'Div', size: .new(640, 224))
Widget divPosition() => const PositionExample();

/// Only the alignment changes.
class PositionExample extends StatelessWidget {
  const PositionExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['Left', 'Center', 'Right'], (index) {
        const positions = <Alignment>[.centerLeft, .center, .centerRight];
        return Div(
          style: .new(
            width: 240,
            height: 80,
            bgColor: const .new(0xffe3f0ff),
            color: const .new(0xff174b86),
            alignment: positions[index],
          ),
          child: 'Hello World',
        );
      });
}
