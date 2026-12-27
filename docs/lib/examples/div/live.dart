import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 不重建卡片：直接把通知源交给文本节点。
class LiveTextExample extends StatefulWidget {
  const LiveTextExample({super.key});

  @override
  State<LiveTextExample> createState() => _LiveTextExampleState();
}

class _LiveTextExampleState extends State<LiveTextExample> {
  final count = ValueNotifier<int>(0);

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: Style(
        vars: const {'accent': Color(0xff6551bb)},
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        borderRadius: BorderRadius.circular(16),
        bgColor: const Color(0xfff1eeff),
        color: const Color(0xff44367b),
      ),
      event: Event(
        cursor: SystemMouseCursors.click,
        onTap: (_) => count.value++,
      ),
      child: Builder(
        builder: (context) {
          final accent = Div.of(context).getVar<Color>('accent');
          return Row(
            mainAxisSize: .min,
            children: [
              const Div(child: '点击签到'),
              const SizedBox(width: 20),
              Div(
                style: Style(color: accent, fontSize: 26, fontWeight: .bold),
                child: count,
              ),
            ],
          );
        },
      ),
    ),
  );
}
