import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Transition;
import 'package:core_widgets/flutter_widgets.dart';

/// Reserve space so the trigger stays put when reversing mid-flight.
class const PresenceExample({super.key}) extends StatefulWidget {
  @override
  State<PresenceExample> createState() => _PresenceState();
}

class _PresenceState extends State<PresenceExample> {
  bool show = true;
  String status = 'Entering';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Button(
        onTap: (_) => setState(() {
          show = !show;
          status = show ? 'Entering' : 'Leaving';
        }),
        child: show ? 'Hide trip' : 'Show trip',
      ),
      SizedBox(
        height: 68,
        child: Center(
          child: Transition(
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
            onAfterEnter: () => setState(() => status = 'Visible'),
            onAfterLeave: () => setState(() => status = 'Removed'),
            child: const Div(child: '08:20  Bath  to  Bristol'),
          ),
        ),
      ),
      Div(style: const .new(fontSize: 13, opacity: .7), child: status),
    ],
  );
}
