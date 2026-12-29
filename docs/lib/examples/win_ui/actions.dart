import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Toggle, split and drop-down buttons.
class const WinActionsExample({super.key}) extends StatefulWidget {
  @override
  State<WinActionsExample> createState() => _WinActionsExampleState();
}

class _WinActionsExampleState extends State<WinActionsExample> {
  bool bold = false;
  String format = 'PDF';
  String result = 'Ready';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      WinToggleButton(
        value: bold,
        onChanged: (v) => setState(() => bold = v),
        child: 'Bold',
      ),
      Wrap(
        alignment: .center,
        spacing: 10,
        runSpacing: 10,
        children: [
          WinSplitButton(
            menuLabel: 'Choose format',
            onPressed: () => setState(() => result = 'Exported: $format'),
            items: [
              for (final type in ['PDF', 'SVG', 'PNG'])
                .new(
                  title: type,
                  onPressed: () => setState(() => format = type),
                ),
            ],
            child: 'Export $format',
          ),
          WinDropDownButton(
            items: [
              for (final mode in ['Draft', 'Final'])
                .new(
                  title: mode,
                  onPressed: () => setState(() => result = mode),
                ),
            ],
            child: 'Mode',
          ),
        ],
      ),
      Text(result, style: .new(fontWeight: bold ? .w700 : .w400)),
    ],
  );
}
