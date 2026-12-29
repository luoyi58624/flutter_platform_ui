import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;

import 'action.dart';

/// Jump and animate.
@Preview(name: 'Jump and animate', group: 'Scroll', size: .new(640, 286))
Widget scrollPosition() => const ScrollPositionExample();

class const ScrollPositionExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final scrollKey = useMemoized(GlobalKey<ScrollState>.new);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region actions
        Wrap(
          spacing: 8,
          children: [
            Jump(
              label: 'Top',
              run: () => scrollKey.currentState?.scrollToStart(),
            ),
            Jump(
              label: 'End',
              run: () => scrollKey.currentState?.scrollToEnd(
                duration: const .new(milliseconds: 400),
              ),
            ),
          ],
        ),
        // #endregion actions
        // #region usage
        SizedBox(
          height: 160,
          child: Scroll(
            key: scrollKey,
            primary: true,
            children: [
              Div(
                style: const .new(
                  padding: .all(16),
                  color: .new(0xff205694),
                  bgColor: .new(0xffecf6ff),
                ),
                child: [for (var i = 1; i <= 24; i++) 'Part $i'].join('\n\n'),
              ),
            ],
          ),
        ),
        // #endregion usage
      ],
    );
  }
}
