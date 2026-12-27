import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 让读者对比单击等待、双击和长按的实际顺序。
class TapExample extends StatefulWidget {
  const TapExample({super.key});

  @override
  State<TapExample> createState() => _TapExampleState();
}

class _TapExampleState extends State<TapExample> {
  String action = '点一下，试试看';
  int taps = 0, doubles = 0, holds = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: .new(
        width: 276,
        height: 112,
        alignment: .center,
        bgColor: const .new(0xffede9ff),
        color: const .new(0xff463688),
        borderRadius: .circular(14),
        onTap: const .new(bgColor: .new(0xffdcd5ff)),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        onTapDown: (_) => setState(() => action = '按下'),
        onTapUp: (_) => setState(() => action = '松开'),
        onTapCancel: (_) => setState(() => action = '已取消'),
        onTap: (_) => setState(() {
          action = '单击';
          taps++;
        }),
        onDoubleTap: (_) => setState(() {
          action = '双击';
          doubles++;
        }),
        onLongPress: (_) => setState(() {
          action = '长按';
          holds++;
        }),
        onSecondaryTap: (_) => setState(() => action = '鼠标右键'),
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            style: const .new(fontSize: 20, fontWeight: .bold),
            child: action,
          ),
          Div(child: '单击 $taps 次   ·   双击 $doubles 次   ·   长按 $holds 次'),
        ],
      ),
    ),
  );
}
