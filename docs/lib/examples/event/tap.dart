import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Tap, double tap and hold.
@Preview(
  name: 'Tap, double tap and hold',
  group: 'EventEngin',
  size: .new(640, 160),
)
Widget eventTap() => const TapExample();

/// Compare the order of single taps, double taps and long presses.
class TapExample extends HookWidget {
  const TapExample({super.key});

  @override
  Widget build(BuildContext context) {
    final action = useState('Try a tap');
    final taps = useState(0);
    final doubles = useState(0);
    final holds = useState(0);

    return Center(
      child: Div(
        style: .new(
          width: 276,
          height: 112,
          alignment: .center,
          bgColor: const .new(0xffede9ff),
          color: const .new(0xff463688),
          borderRadius: .circular(14),
          onTap: const .new(bgColor: .new(0xffdcd5ff)),
        ),
        event: .new(
          cursor: SystemMouseCursors.click,
          onTapDown: (_) => action.value = 'Down',
          onTapUp: (_) => action.value = 'Up',
          onTapCancel: (_) => action.value = 'Cancelled',
          onTap: (_) {
            action.value = 'Tap';
            taps.value++;
          },
          onDoubleTap: (_) {
            action.value = 'Double';
            doubles.value++;
          },
          onLongPress: (_) {
            action.value = 'Hold';
            holds.value++;
          },
          onSecondaryTap: (_) => action.value = 'Right click',
        ),
        child: Column(
          mainAxisSize: .min,
          spacing: 12,
          children: [
            Div(
              style: const .new(fontSize: 20, fontWeight: .bold),
              child: action.value,
            ),
            Div(
              child:
                  'Tap ${taps.value}  /  Two ${doubles.value}  /  Hold ${holds.value}',
            ),
          ],
        ),
      ),
    );
  }
}
