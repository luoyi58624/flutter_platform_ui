import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Event bubbling.
@Preview(name: 'Event bubbling', group: 'EventEngin', size: .new(640, 236))
Widget eventPropagation() => const PropagationExample();

/// Let one action bubble and stop the other.
class PropagationExample extends HookWidget {
  const PropagationExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final outer = useState(0);
    final inner = useState(0);

    void countTap() => inner.value++;

    return Center(
      child: Div(
        style: .new(
          padding: const .all(18),
          bgColor: const .new(0xffe3f5f1),
          color: const .new(0xff134d46),
          borderRadius: .circular(16),
        ),
        event: .new(onTap: (_) => outer.value++),
        child: Column(
          mainAxisSize: .min,
          children: [
            Div(child: 'Inner ${inner.value}   /   Outer ${outer.value}'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: .center,
              children: [
                TapTarget(label: 'Bubble', onPressed: countTap),
                StopPropagation(
                  child: TapTarget(label: 'Stop', onPressed: countTap),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Report the tap and let the parent decide whether to stop it.
class const TapTarget({
  super.key,
  required final String label,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      bgColor: const .new(0xff0b7368),
      color: const .new(0xffffffff),
      padding: const .symmetric(horizontal: 14, vertical: 10),
      borderRadius: .circular(10),
      cursor: SystemMouseCursors.click,
      onTap: const .new(opacity: 0.7),
    ),
    event: .new(onTap: (_) => onPressed()),
    child: label,
  );
}
// #endregion implementation
