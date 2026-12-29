import 'package:core_widgets/base_widgets.dart' show Button, Dialog;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

/// Return a value from a plain dialog.
class const BaseDialogExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final label = useState('Pick a seat');

    return Button(
      child: label.value,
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
                    Button(
                      child: name,
                      onTap: (_) => Navigator.pop(panel, name),
                    ),
                ],
              ),
            ),
          ),
        );
        if (context.mounted && seat != null) label.value = 'Seat $seat';
      },
    );
  }
}
