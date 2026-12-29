import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Accept a preset or keep a new value after submission.
class const WinComboExample({super.key}) extends StatefulWidget {
  @override
  State<WinComboExample> createState() => _WinComboState();
}

class _WinComboState extends State<WinComboExample> {
  String value = 'Home';
  String saved = 'Home';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        WinSimpleComboBox(
          value: value,
          height: 160,
          semanticLabel: 'Location',
          options: [
            for (final place in ['Home', 'Hotel', 'Office', 'Studio', 'Train'])
              .new(value: place),
          ],
          onChanged: (v) => setState(() => value = v),
          onSubmitted: (v) => setState(() => saved = v),
        ),
        Text(
          'Saved: $saved',
          style: const .new(maxLines: 1, textOverflow: .ellipsis),
        ),
      ],
    ),
  );
}
