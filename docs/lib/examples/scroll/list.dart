import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, VirtualListController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized;

import 'action.dart';

class const ScrollList({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final rows = useMemoized(VirtualListController.new);

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          spacing: 8,
          children: [
            Jump(label: 'Row 1', run: () => rows.jumpToIndex(0)),
            Jump(label: 'Jump 90k', run: () => rows.jumpToIndex(89999)),
          ],
        ),
        // #region list
        SizedBox(
          height: 216,
          child: Scroll.virtual(
            segments: [
              VirtualList.builder(
                controller: rows,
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
