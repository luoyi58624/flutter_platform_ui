import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Drag a calendar range of up to seven days.
class const WinRangeExample({super.key}) extends StatefulWidget {
  @override
  State<WinRangeExample> createState() => _WinRangeExampleState();
}

class _WinRangeExampleState extends State<WinRangeExample> {
  WinDateRange range = .new(.new(2027, 4, 4), .new(2027, 4, 7));

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      WinRangeCalendar(
        selection: range,
        maxDays: 7,
        rowHeight: 30,
        onRangeChanged: (v) => setState(() => range = v),
      ),
      Text('Days: ${range.days} / 7'),
    ],
  );
}
