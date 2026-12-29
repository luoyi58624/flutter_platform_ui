import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollDriver;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import 'action.dart';

class const ScrollPositionExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final driver = useMemoized(ScrollDriver.new);
    useEffect(() => driver.dispose, [driver]);

    return Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        // #region actions
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'Top', run: () => driver.jumpTo(0)),
            Jump(
              label: 'End',
              run: () => driver.animateTo(
                driver.position.maxScrollExtent,
                duration: const .new(milliseconds: 400),
              ),
            ),
          ],
        ),
        // #endregion actions
        // #region usage
        SizedBox(
          height: 160,
          child: Scroll.single(
            controller: driver,
            primary: true,
            child: Div(
              style: const .new(
                padding: .all(16),
                color: .new(0xff205694),
                bgColor: .new(0xffecf6ff),
              ),
              child: [for (var i = 1; i <= 24; i++) 'Part $i'].join('\n\n'),
            ),
          ),
        ),
        // #endregion usage
      ],
    );
  }
}
