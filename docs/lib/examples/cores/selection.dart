import 'package:core_widgets/cores.dart' show Div, DocsSelection;
import 'package:core_widgets/flutter_widgets.dart';

/// Keep the selection status outside the document.
class const SelectTextExample({super.key}) extends StatefulWidget {
  @override
  State<SelectTextExample> createState() => _SelectTextState();
}

class _SelectTextState extends State<SelectTextExample> {
  String? selected;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      DocsSelection(
        onSelectionChanged: (value) => setState(() => selected = value),
        longPressSelection: .paragraph,
        child: const Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          spacing: 8,
          children: [
            Div(child: 'A morning by the lake.'),
            Div(
              style: .new(userSelect: .none, opacity: .55),
              child: 'Midday (excluded)',
            ),
            Div(child: 'A late ferry home.'),
            Div(
              style: .new(userSelect: .all),
              child: 'Ticket FD-028',
            ),
          ],
        ),
      ),
      Div(
        child: selected == null
            ? 'Drag or hold the text'
            : 'Selected: ${selected!.length}',
      ),
    ],
  );
}
