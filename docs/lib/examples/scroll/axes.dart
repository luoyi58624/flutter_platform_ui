import 'package:core_widgets/cores.dart'
    show Div, Scroll, ScrollState, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;

import 'action.dart';

/// Two axes.
@Preview(name: 'Two axes', group: 'Scroll', size: .new(640, 352))
Widget scrollAxes() => const ScrollAxes();

class const ScrollAxes({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final key = useMemoized(GlobalKey<ScrollState>.new);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'Right', run: () => key.currentState!.scrollBy(x: 96)),
            Jump(label: 'Down', run: () => key.currentState!.scrollBy(y: 44)),
          ],
        ),
        // #region axes
        SizedBox(
          height: 220,
          child: Scroll(
            key: key,
            scrollAxis: null,
            children: [
              VirtualList.builder(
                itemCount: 10000,
                itemExtent: 44,
                itemBuilder: (context, i) => Row(
                  mainAxisSize: .min,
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
