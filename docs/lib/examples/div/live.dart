import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useValueNotifier;

/// Check in.
@Preview(name: 'Check in', group: 'Div', size: .new(640, 128))
Widget divLive() => const LiveTextExample();

/// Update text without rebuilding the card.
class LiveTextExample extends HookWidget {
  const LiveTextExample({super.key});

  @override
  Widget build(BuildContext context) {
    final count = useValueNotifier(0);

    return Center(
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
}
