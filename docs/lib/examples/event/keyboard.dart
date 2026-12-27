import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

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
      style: .new(
        width: 238,
        height: 66,
        alignment: .center,
        color: const .new(0xffffffff),
        bgColor: const .new(0xff116d61),
        borderRadius: .circular(12),
        onFocus: const .new(
          outline: .new(outlineColor: .new(0xffcf8522), outlineWidth: 3),
        ),
        onTap: const .new(opacity: .75),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        config: const .new(keyboardActivation: .button),
        onTapDown: (e) => e.requestFocus(),
        onTap: (e) => add(e.keyEvent == null ? '点击' : '键盘'),
      ),
      semantics: .new(
        button: true,
        label: '加一',
        value: '$count',
        onTap: () => add('读屏'),
      ),
      child: count == 0 ? source : '$source  ·  累计 $count 次',
    ),
  );
}
