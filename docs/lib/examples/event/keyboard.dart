import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 同一按钮接受指针和按键，并显示最近一次操作来自哪里。
class KeyboardExample extends StatefulWidget {
  const KeyboardExample({super.key});

  @override
  State<KeyboardExample> createState() => _KeyboardExampleState();
}

class _KeyboardExampleState extends State<KeyboardExample> {
  int count = 0;
  String source = '点我，或用 Tab 选中我';

  void add(String label) => setState(() {
    count++;
    source = label;
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: Style(
        width: 238,
        height: 66,
        alignment: Alignment.center,
        color: const Color(0xffffffff),
        bgColor: const Color(0xff116d61),
        borderRadius: BorderRadius.circular(12),
        onFocus: const Style(
          outline: Outline(outlineColor: Color(0xffcf8522), outlineWidth: 3),
        ),
        onTap: const Style(opacity: .75),
      ),
      event: Event(
        cursor: SystemMouseCursors.click,
        config: const EventConfig(keyboardActivation: .button),
        onTapDown: (e) => e.requestFocus(),
        onTap: (e) => add(e.keyEvent == null ? '点击' : '键盘'),
      ),
      semantics: Semantics(
        button: true,
        label: '加一',
        value: '$count',
        onTap: () => add('读屏'),
      ),
      child: count == 0 ? source : '$source  ·  累计 $count 次',
    ),
  );
}
