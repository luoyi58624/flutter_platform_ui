import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Popup, PopupState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

/// Use a key at the trigger and Popup.of inside the panel.
class const ManualPopupExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final popup = useMemoized(GlobalKey<PopupState>.new);
    final ready = useState(false);
    final open = useState(false);
    final status = useState('No selection');

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Div(child: status.value),
        Button(
          onTap: (_) {
            popup.currentState!.close();

            ready.value = !ready.value;
            status.value = ready.value ? '1 selected' : 'No selection';
          },
          child: ready.value ? 'Deselect' : 'Select ticket',
        ),
        Popup(
          key: popup,
          dismissOn: const {.escape},
          preventBack: true,
          onOpening: (_) {
            if (!ready.value) status.value = 'Select a ticket first';
            return ready.value;
          },
          onOpenChanged: (value) => open.value = value,
          transition: const .connected(),
          popupBuilder: (_, child) => Div(
            style: .new(
              bgColor: const .new(0xff173d39),
              color: const .new(0xffffffff),
              borderRadius: .circular(8),
              padding: const .all(14),
            ),
            child: child,
          ),
          builder: (panel) => Button(
            onTap: (_) => Popup.of(panel).close(),
            child: 'Coach 2 - Close',
          ),
          child: Button(
            expanded: open.value,
            style: const .new(
              padding: .all(10),
              bgColor: .new(0xff087565),
              color: .new(0xffffffff),
            ),
            onTap: (_) => popup.currentState!.toggle(),
            child: open.value ? 'Close' : 'Details',
          ),
        ),
      ],
    );
  }
}
