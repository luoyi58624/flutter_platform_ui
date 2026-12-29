import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Transition;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import 'start.dart' show CoreExample;

/// Enter and leave.
@Preview(name: 'Enter and leave', group: 'Div', size: .new(640, 254))
Widget divPresence() => const CoreExample(child: PresenceExample());

/// Reserve space so the trigger stays put when reversing mid-flight.
class const PresenceExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final show = useState(true);
    final status = useState('Entering');

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Button(
          onTap: (_) {
            show.value = !show.value;
            status.value = show.value ? 'Entering' : 'Leaving';
          },
          child: show.value ? 'Hide trip' : 'Show trip',
        ),
        SizedBox(
          height: 68,
          child: Center(
            child: SlideFade(
              show: show.value,
              onShown: () => status.value = 'Visible',
              onHidden: () => status.value = 'Removed',
              child: const Div(child: '08:20  Bath  to  Bristol'),
            ),
          ),
        ),
        Div(style: const .new(fontSize: 13, opacity: .7), child: status.value),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Reverse the same transition if the target changes mid-flight.
class const SlideFade({
  super.key,
  required final bool show,
  required final VoidCallback onShown,
  required final VoidCallback onHidden,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Transition(
    show: show,
    reverse: true,
    enter: .new(
      padding: const .all(16),
      borderRadius: .circular(12),
      color: const .new(0xffffffff),
      bgColor: const .new(0xff087565),
      opacity: 1,
      transform: const .translateY(0),
      starting: const .new(opacity: 0, transform: .translateY(-18)),
      transition: const [
        .fields({.opacity, .transform}, .new(milliseconds: 550)),
      ],
    ),
    onAfterEnter: onShown,
    onAfterLeave: onHidden,
    child: child,
  );
}
// #endregion implementation
