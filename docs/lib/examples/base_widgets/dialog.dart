import 'package:core_widgets/base_widgets.dart' show Button, Dialog;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Return a value from a plain dialog.
@Preview(
  name: 'Return a value from a plain dialog',
  group: 'Base widgets',
  size: .new(640, 244),
)
Widget baseDialog() => const CoreExample(child: BaseDialogExample());

/// Return a value from a plain dialog.
class const BaseDialogExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final label = useState('Pick a seat');

    return Button(
      child: label.value,
      onTap: (_) async {
        final seat = await Dialog.show<String>(
          context,
          builder: (_) => const SeatPicker(seats: ['1A', '1B', '1C']),
        );
        if (context.mounted && seat != null) label.value = 'Seat $seat';
      },
    );
    // #endregion usage
  }
}

// #region implementation
/// Return the chosen seat through the dialog route.
class const SeatPicker({super.key, required final List<String> seats})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      style: const .new(
        bgColor: .new(0xffffffff),
        color: .new(0xff202938),
        padding: .all(16),
      ),
      child: Wrap(
        spacing: 20,
        children: [
          for (final name in seats)
            Button(child: name, onTap: (_) => Navigator.pop(context, name)),
        ],
      ),
    ),
  );
}
// #endregion implementation
