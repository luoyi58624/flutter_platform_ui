import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Compare the order of single taps, double taps and long presses.
class TapExample extends StatefulWidget {
  const TapExample({super.key});

  @override
  State<TapExample> createState() => _TapExampleState();
}

class _TapExampleState extends State<TapExample> {
  String action = 'Try a tap';
  int taps = 0, doubles = 0, holds = 0;

  @override
  Widget build(BuildContext context) => Center(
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
        onTapDown: (_) => setState(() => action = 'Down'),
        onTapUp: (_) => setState(() => action = 'Up'),
        onTapCancel: (_) => setState(() => action = 'Cancelled'),
        onTap: (_) => setState(() {
          action = 'Tap';
          taps++;
        }),
        onDoubleTap: (_) => setState(() {
          action = 'Double';
          doubles++;
        }),
        onLongPress: (_) => setState(() {
          action = 'Hold';
          holds++;
        }),
        onSecondaryTap: (_) => setState(() => action = 'Right click'),
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            style: const .new(fontSize: 20, fontWeight: .bold),
            child: action,
          ),
          Div(child: 'Tap $taps  /  Two $doubles  /  Hold $holds'),
        ],
      ),
    ),
  );
}
