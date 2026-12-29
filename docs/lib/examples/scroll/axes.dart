import 'package:core_widgets/cores.dart'
    show Div, ScrollDriver, TwoAxisScroll, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import 'action.dart';

class const ScrollAxes({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final x = useMemoized(ScrollDriver.new);
    final y = useMemoized(ScrollDriver.new);
    useEffect(() => x.dispose, [x]);
    useEffect(() => y.dispose, [y]);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'Right', run: () => x.jumpTo(x.offset + 96)),
            Jump(label: 'Down', run: () => y.jumpTo(y.offset + 44)),
          ],
        ),
        // #region axes
        SizedBox(
          height: 220,
          child: TwoAxisScroll.virtual(
            horizontalController: x,
            verticalController: y,
            contentWidth: (width) => 12 * 96,
            segments: [
              VirtualList.builder(
                itemCount: 10000,
                itemExtent: 44,
                itemBuilder: (context, i) => Row(
                  children: [
                    for (var j = 0; j < 12; j++)
                      Div(
                        style: .new(
                          width: 96,
                          height: 44,
                          alignment: .center,
                          color: const .new(0xff194e88),
                          bgColor: (i + j).isEven
                              ? const .new(0xffdceeff)
                              : const .new(0xfff0f7ff),
                        ),
                        child: '${String.fromCharCode(65 + j)}${i + 1}',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // #endregion axes
      ],
    );
  }
}
