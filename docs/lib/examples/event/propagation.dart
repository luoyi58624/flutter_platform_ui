import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 同一张卡片中，一处允许冒泡，另一处只处理自己的点击。
class PropagationExample extends StatefulWidget {
  const PropagationExample({super.key});

  @override
  State<PropagationExample> createState() => _PropagationExampleState();
}

class _PropagationExampleState extends State<PropagationExample> {
  int outer = 0, inner = 0;

  Widget action(String title) => Div(
    style: Style(
      bgColor: const Color(0xff0b7368),
      color: const Color(0xffffffff),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: BorderRadius.circular(10),
      onTap: const Style(opacity: 0.7),
    ),
    event: Event(
      cursor: SystemMouseCursors.click,
      onTap: (_) => setState(() => inner++),
    ),
    child: title,
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: Style(
        padding: const EdgeInsets.all(18),
        bgColor: const Color(0xffe3f5f1),
        color: const Color(0xff134d46),
        borderRadius: BorderRadius.circular(16),
      ),
      event: Event(onTap: (_) => setState(() => outer++)),
      child: Column(
        mainAxisSize: .min,
        children: [
          Div(child: '内层 $inner 次   /   外层 $outer 次'),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: .center,
            children: [
              action('允许冒泡'),
              StopPropagation(child: action('只改内层')),
            ],
          ),
        ],
      ),
    ),
  );
}
