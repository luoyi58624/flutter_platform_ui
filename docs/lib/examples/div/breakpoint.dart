import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Container breakpoints.
@Preview(name: 'Container breakpoints', group: 'Div', size: .new(640, 168))
Widget divBreakpoint() => const BreakpointExample();

/// Use local width instead of the full window width.
class BreakpointExample extends StatelessWidget {
  const BreakpointExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['Narrow', 'Wide'], (
    index,
  ) {
    return SizedBox(
      width: index == 0 ? 146 : 280,
      child: BreakpointProvider.container(
        data: const .new(xs: 180, sm: 300),
        child: Builder(
          builder: (context) => Div(
            style: .new(
              width: '100%',
              alignment: .center,
              padding: const .all(16),
              borderRadius: .circular(12),
              bgColor: const .new(0xffdceee9),
              color: const .new(0xff144e45),
              xs: const .new(
                bgColor: .new(0xffe9e5ff),
                color: .new(0xff443486),
              ),
            ),
            child: context.xs ? '8 stops' : 'Lake  to  Library    ·    8 stops',
          ),
        ),
      ),
    );
  });
}
