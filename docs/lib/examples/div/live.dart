import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Update text without rebuilding the card.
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
      style: .new(
        vars: const {'accent': Color(0xff6551bb)},
        padding: const .symmetric(horizontal: 24, vertical: 16),
        borderRadius: .circular(16),
        bgColor: const .new(0xfff1eeff),
        color: const .new(0xff44367b),
      ),
      event: .new(
        cursor: SystemMouseCursors.click,
        onTap: (_) => count.value++,
      ),
      child: Builder(
        builder: (context) {
          final accent = context.div.getVar<Color>('accent');
          return Row(
            mainAxisSize: .min,
            children: [
              const Div(child: 'Check in'),
              const SizedBox(width: 20),
              Div(
                style: .new(color: accent, fontSize: 26, fontWeight: .bold),
                child: count,
              ),
            ],
          );
        },
      ),
    ),
  );
}
