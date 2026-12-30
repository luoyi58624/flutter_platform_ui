import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 滚动的是卡片中的文档列表，而不是画廊外层；选择保留在当前列表中。
class ScrollExample extends StatefulWidget {
  const ScrollExample({super.key});

  @override
  State<ScrollExample> createState() => _ScrollExampleState();
}

class _ScrollExampleState extends State<ScrollExample> {
  static const _latest = 20;
  int _selected = _latest;

  @override
  Widget build(BuildContext context) => MyCard(
    title: '最近的文档',
    inset: false,
    child: SizedBox(
      height: 5 * 56,
      child: Scroll(
        primary: false,
        children: <Widget>[
          for (var i = _latest; i > 0; i--)
            AndroidListTile(
              leading: _selected == i ? Icons.check_circle : Icons.description_outlined,
              title: '第 $i 次会议纪要',
              selected: _selected == i,
              onTap: (_) => setState(() => _selected = i),
            ),
        ],
      ),
    ),
  );
}
