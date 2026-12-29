import 'package:core_widgets/base_widgets.dart' show Button, Dialog;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Return a value from a plain dialog.
class const BaseDialogExample({super.key}) extends StatefulWidget {
  @override
  State<BaseDialogExample> createState() => _BaseDialogExampleState();
}

class _BaseDialogExampleState extends State<BaseDialogExample> {
  String value = 'Pick a seat';

  @override
  Widget build(BuildContext context) => Button(
    child: value,
    onTap: (_) async {
      final seat = await Dialog.show<String>(
        context,
        builder: (panel) => Center(
          child: Div(
            style: const .new(
              bgColor: .new(0xffffffff),
              color: .new(0xff202938),
              padding: .all(16),
            ),
            child: Wrap(
              spacing: 20,
              children: [
                for (final name in ['1A', '1B', '1C'])
                  Button(child: name, onTap: (_) => Navigator.pop(panel, name)),
              ],
            ),
          ),
        ),
      );
      if (mounted && seat != null) setState(() => value = 'Seat $seat');
    },
  );
}
