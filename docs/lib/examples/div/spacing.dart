import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Padding and margin.
@Preview(name: 'Padding and margin', group: 'Div', size: .new(640, 224))
Widget divSpacing() => const SpacingExample();

/// Compare padding and margin around the orange box.
class SpacingExample extends StatelessWidget {
  const SpacingExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['None', 'Inner', 'Outer'], (index) {
        const EdgeInsets gap = .all(20);
        return Div(
          style: const .new(bgColor: .new(0xffe4defb)),
          child: Div(
            style: .new(
              bgColor: const .new(0xffffba78),
              padding: index == 1 ? gap : null,
              margin: index == 2 ? gap : null,
              border: const .all(borderWidth: 2, borderColor: .new(0xffb96420)),
            ),
            child: const Div(
              style: .new(
                width: 152,
                height: 44,
                alignment: .center,
                bgColor: .new(0xfffffbf3),
                color: .new(0xff70330f),
              ),
              child: 'Hello World',
            ),
          ),
        );
      });
}
