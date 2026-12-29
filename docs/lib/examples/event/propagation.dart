import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Let one action bubble and stop the other.
class PropagationExample extends StatefulWidget {
  const PropagationExample({super.key});

  @override
  State<PropagationExample> createState() => _PropagationExampleState();
}

class _PropagationExampleState extends State<PropagationExample> {
  int outer = 0, inner = 0;

  Widget action(String title) => Div(
    style: .new(
      bgColor: const .new(0xff0b7368),
      color: const .new(0xffffffff),
      padding: const .symmetric(horizontal: 14, vertical: 10),
      borderRadius: .circular(10),
      onTap: const .new(opacity: 0.7),
    ),
    event: .new(
      cursor: SystemMouseCursors.click,
      onTap: (_) => setState(() => inner++),
    ),
    child: title,
  );

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: .new(
        padding: const .all(18),
        bgColor: const .new(0xffe3f5f1),
        color: const .new(0xff134d46),
        borderRadius: .circular(16),
      ),
      event: .new(onTap: (_) => setState(() => outer++)),
      child: Column(
        mainAxisSize: .min,
        children: [
          Div(child: 'Inner $inner   /   Outer $outer'),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: .center,
            children: [
              action('Bubble'),
              StopPropagation(child: action('Stop')),
            ],
          ),
        ],
      ),
    ),
  );
}
