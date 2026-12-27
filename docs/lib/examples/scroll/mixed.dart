import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualList, VirtualPadding;
import 'package:core_widgets/flutter_widgets.dart';

class const ScrollMixed({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scroll.virtual(
    segments: [
      const Div(
        style: .new(
          fontSize: 18,
          fontWeight: .w600,
          padding: .all(12),
          color: .new(0xff155951),
          bgColor: .new(0xffd8f5ed),
        ),
        child: '阅读笔记',
      ),
      VirtualPadding(
        padding: const .symmetric(vertical: 12),
        child: VirtualList.builder(
          itemCount: 30,
          spacing: 6,
          itemBuilder: (context, i) => Div(
            style: const .new(
              color: .new(0xff205694),
              bgColor: .new(0xffecf6ff),
              padding: .all(12),
            ),
            child: i.isEven
                ? '第 ${i + 1} 页 · 只记下一个想法。'
                : '第 ${i + 1} 页 · 留一个问题。\n这段文字换了行，下面的内容会跟着往下移。',
          ),
        ),
      ),
      const Div(
        style: .new(
          height: 40,
          alignment: .center,
          color: .new(0xff155951),
          bgColor: .new(0xffd8f5ed),
        ),
        child: '读完了',
      ),
    ],
  );
}
