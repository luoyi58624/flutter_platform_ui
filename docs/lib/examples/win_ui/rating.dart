import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Half-star ratings and feedback states.
class const WinRatingExample({super.key}) extends StatefulWidget {
  @override
  State<WinRatingExample> createState() => _WinRatingExampleState();
}

class _WinRatingExampleState extends State<WinRatingExample> {
  double score = 3.5;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      WinRatingControl(
        value: score,
        allowHalf: true,
        onChanged: (v) => setState(() => score = v),
        semanticLabel: 'Rate',
      ),
      Text('$score / 5'),
      WinInfoBar(
        score == 0
            ? 'Choose a score'
            : score < 3
            ? 'Needs work'
            : 'Thanks!',
        severity: score == 0
            ? .info
            : score < 3
            ? .warning
            : .success,
      ),
    ],
  );
}
