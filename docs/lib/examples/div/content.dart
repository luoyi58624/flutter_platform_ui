import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Rich content.
@Preview(name: 'Rich content', group: 'Div', size: .new(640, 240))
Widget divContent() => const ContentExample();

/// Keep the box and swap its content.
class ContentExample extends StatelessWidget {
  const ContentExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['Text', 'Rich', 'Stack'], (index) {
        final Object content = switch (index) {
          0 => 'Only 3 left',
          1 => const [
            'Only ',
            Text(
              '3',
              style: .new(
                fontSize: 26,
                fontWeight: .bold,
                color: .new(0xffbb4c1f),
              ),
            ),
            ' left',
          ],
          _ => const Column(
            mainAxisSize: .min,
            children: [
              Div(child: 'Tickets left'),
              Div(
                style: .new(fontSize: 22, fontWeight: .bold),
                child: '3',
              ),
            ],
          ),
        };
        return Div(
          style: .new(
            width: 210,
            height: 82,
            alignment: .center,
            bgColor: const .new(0xffffefd9),
            color: const .new(0xff69401a),
            borderRadius: .circular(12),
          ),
          child: content,
        );
      });
}
