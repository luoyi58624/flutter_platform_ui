import 'package:core_widgets/cores.dart' show Div, Scroll, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useValueListenable;

/// Recycle by type.
@Preview(name: 'Recycle by type', group: 'Scroll', size: .new(640, 294))
Widget scrollRecycle() => const ScrollRecycle();

class const ScrollRecycle({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return Scroll(
      children: [
        VirtualList.recycler(
          itemCount: 10000,
          itemExtent: 40,
          itemType: (i) => i % 5 == 0 ? 'Title' : 'Body',
          maxRecycledItems: 6,
          itemBuilder: (_, index) => RecycledRow(index: index),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Read the live index rather than the index at creation time.
class const RecycledRow({super.key, required final ValueListenable<int> index})
    extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final i = useValueListenable(index);
    final header = i % 5 == 0;
    return Div(
      style: .new(
        alignment: .centerLeft,
        padding: const .symmetric(horizontal: 12),
        color: const .new(0xff086457),
        bgColor: header ? const .new(0xffd8f5ed) : const .new(0xfff2fbf9),
      ),
      child: header ? 'Group ${i ~/ 5 + 1}' : 'Item ${i ~/ 5 * 4 + i % 5}',
    );
  }
}
// #endregion implementation
