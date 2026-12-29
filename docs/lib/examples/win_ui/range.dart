import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:win_ui/win_ui.dart';

/// Drag a calendar range of up to seven days.
class const WinRangeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final range = useState<WinDateRange>(
      .new(.new(2027, 4, 4), .new(2027, 4, 7)),
    );

    return Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        WinRangeCalendar(
          selection: range.value,
          maxDays: 7,
          rowHeight: 30,
          onRangeChanged: (v) => range.value = v,
        ),
        Text('Days: ${range.value.days} / 7'),
      ],
    );
    // #endregion usage
  }
}
