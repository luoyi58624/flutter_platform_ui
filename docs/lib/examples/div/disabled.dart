import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 禁用时不能继续点，恢复后保留之前的数量。
class DisabledExample extends StatefulWidget {
  const DisabledExample({super.key});

  @override
  State<DisabledExample> createState() => _DisabledExampleState();
}

class _DisabledExampleState extends State<DisabledExample> {
  int count = 0;

  @override
  Widget build(BuildContext context) => Picker(
    const ['可操作', '禁用'],
    (index) => Div(
      disabled: index == 1,
      style: Style(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        borderRadius: BorderRadius.circular(12),
        bgColor: const Color(0xff087565),
        color: const Color(0xffffffff),
        onDisabled: const Style(
          bgColor: Color(0xffe1e5ea),
          color: Color(0xff637083),
        ),
      ),
      event: Event(
        onTap: (_) => setState(() => count++),
        cursor: SystemMouseCursors.click,
      ),
      child: '加入购物袋  ·  $count',
    ),
  );
}
