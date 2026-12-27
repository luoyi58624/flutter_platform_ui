import 'package:core_widgets/cores.dart' show Div, Scroll, VirtualList;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollRecycle({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scroll.virtual(
    segments: [
      VirtualList.recycler(
        itemCount: 10000,
        itemExtent: 40,
        itemType: (i) => i % 5 == 0 ? '标题' : '正文',
        maxRecycledItems: 6,
        itemBuilder: (context, index) {
          // 同类条目才会互相复用，标题样式不用每次重算。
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
                    ? '第 ${i ~/ 5 + 1} 组'
                    : '条目 ${i ~/ 5 * 4 + i % 5}',
              ),
            ),
          );
        },
      ),
    ],
  );
}
