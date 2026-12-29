import 'package:core_widgets/cores.dart' show Div, Scroll, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollRecycle({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scroll.virtual(
    segments: [
      VirtualList.recycler(
        itemCount: 10000,
        itemExtent: 40,
        itemType: (i) => i % 5 == 0 ? 'Title' : 'Body',
        maxRecycledItems: 6,
        itemBuilder: (context, index) {
          // Only recycle rows of the same type.
          final header = index.value % 5 == 0;
          return Div(
            style: .new(
              alignment: .centerLeft,
              padding: const .symmetric(horizontal: 12),
              color: const .new(0xff086457),
              bgColor: header ? const .new(0xffd8f5ed) : const .new(0xfff2fbf9),
            ),
            child: ValueListenableBuilder(
              valueListenable: index,
              builder: (context, i, _) => Div(
                child: header
                    ? 'Group ${i ~/ 5 + 1}'
                    : 'Item ${i ~/ 5 * 4 + i % 5}',
              ),
            ),
          );
        },
      ),
    ],
  );
}
