import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Select all with a mixed state.
class const M2ChecksExample({super.key}) extends StatefulWidget {
  @override
  State<M2ChecksExample> createState() => _M2ChecksExampleState();
}

class _M2ChecksExampleState extends State<M2ChecksExample> {
  final selected = {'Mail'};
  static const sources = ['Mail', 'Tasks', 'Notes'];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .start,
    children: [
      M2Checkbox<bool>.toggle(
        label: 'Select all',
        controlled: true,
        value: selected.length == sources.length,
        indeterminate: selected.isNotEmpty && selected.length < sources.length,
        onChanged: (v) => setState(() {
          selected.clear();
          if (v) selected.addAll(sources);
        }),
      ),
      for (final source in sources)
        M2Checkbox<bool>.toggle(
          label: source,
          controlled: true,
          value: selected.contains(source),
          onChanged: (v) => setState(() {
            if (v) {
              selected.add(source);
            } else {
              selected.remove(source);
            }
          }),
        ),
    ],
  );
}
