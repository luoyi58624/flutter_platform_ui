import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Text overflow.
@Preview(name: 'Text overflow', group: 'Div', size: .new(640, 260))
Widget divOverflow() => const OverflowExample();

/// Switch between a title, summary and full text.
class OverflowExample extends StatelessWidget {
  const OverflowExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['One', 'Two', 'All'], (index) {
        return Div(
          style: .new(
            width: 264,
            padding: const .all(14),
            borderRadius: .circular(12),
            bgColor: const .new(0xffebeff8),
            color: const .new(0xff253358),
            fontSize: 15,
            maxLines: index == 2 ? null : index + 1,
            textOverflow: index == 2 ? .clip : .ellipsis,
          ),
          child:
              'Tonight at eight, a film on the roof. '
              'Bring a jacket. '
              'Rain? Meet inside.',
        );
      });
}
