import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Progress transition.
@Preview(name: 'Progress transition', group: 'Div', size: .new(640, 132))
Widget divProgress() => const ProgressExample();

/// Animate changes without a separate controller.
class ProgressExample extends StatelessWidget {
  const ProgressExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['20%', '60%', '100%'], (
    index,
  ) {
    const widths = ['20%', '60%', '100%'];
    return Div(
      style: .new(
        width: 300,
        bgColor: const .new(0xffe2e8ef),
        borderRadius: .circular(8),
        alignment: .centerLeft,
      ),
      child: Div(
        style: .new(
          width: widths[index],
          height: 16,
          borderRadius: .circular(8),
          bgColor: index == 2 ? const .new(0xff0c8871) : const .new(0xff6653b6),
          transition: const [
            .fields({.width, .bgColor}, .new(milliseconds: 500)),
          ],
        ),
      ),
    );
  });
}
