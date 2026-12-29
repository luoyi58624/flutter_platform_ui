import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, Popup, PopupState;
import 'package:core_widgets/flutter_widgets.dart';

/// Use a key at the trigger and Popup.of inside the panel.
class const ManualPopupExample({super.key}) extends StatefulWidget {
  @override
  State<ManualPopupExample> createState() => _ManualPopupState();
}

class _ManualPopupState extends State<ManualPopupExample> {
  final popup = GlobalKey<PopupState>();
  bool ready = false;
  bool open = false;
  String status = 'No selection';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      Div(child: status),
      Button(
        onTap: (_) {
          popup.currentState!.close();
          setState(() {
            ready = !ready;
            status = ready ? '1 selected' : 'No selection';
          });
        },
        child: ready ? 'Deselect' : 'Select ticket',
      ),
      Popup(
        key: popup,
        dismissOn: const {.escape},
        preventBack: true,
        onOpening: (_) {
          if (!ready) setState(() => status = 'Select a ticket first');
          return ready;
        },
        onOpenChanged: (value) => setState(() => open = value),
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
          expanded: open,
          style: const .new(
            padding: .all(10),
            bgColor: .new(0xff087565),
            color: .new(0xffffffff),
          ),
          onTap: (_) => popup.currentState!.toggle(),
          child: open ? 'Close' : 'Details',
        ),
      ),
    ],
  );
}
