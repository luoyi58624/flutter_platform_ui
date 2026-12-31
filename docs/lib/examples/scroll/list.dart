import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;

import 'action.dart';

/// Jump to row 90000.
@Preview(name: 'Jump to row 90000', group: 'Scroll', size: .new(640, 348))
Widget scrollList() => const ScrollList();

class const ScrollList({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final rows = useMemoized(GlobalKey<ScrollState>.new);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'Row 1', run: () => rows.currentState!.jumpToIndex(0)),
            Jump(
              label: 'Jump 90k',
              run: () => rows.currentState!.jumpToIndex(89999),
            ),
          ],
        ),
        // #region list
        SizedBox(
          height: 216,
          child: Scroll(
            key: rows,
            children: [
              VirtualList.builder(
                itemCount: 100000,
                itemExtent: 36,
                itemBuilder: (context, i) => Div(
                  style: .new(
                    alignment: .center,
                    color: const .new(0xff155951),
                    bgColor: i.isEven
                        ? const .new(0xffdef6f0)
                        : const .new(0xffeffaf7),
                  ),
                  child: 'Row ${i + 1}',
                ),
              ),
            ],
          ),
        ),
        // #endregion list
      ],
    );
  }
}
