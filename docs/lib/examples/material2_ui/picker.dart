import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Link the city column to the region.
class M2PickerExample extends StatefulWidget {
  const M2PickerExample({super.key});

  @override
  State<M2PickerExample> createState() => _M2PickerExampleState();
}

class _M2PickerExampleState extends State<M2PickerExample> {
  String path = 'West / Bath';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 10,
    children: [
      M2Picker<String>(
        columnLabels: const ['Region', 'City'],
        options: const [
          .new(
            value: 'West',
            children: [
              .new(value: 'Bath'),
              .new(value: 'Bristol'),
            ],
          ),
          .new(
            value: 'East',
            children: [
              .new(value: 'Ely'),
              .new(value: 'Norwich'),
            ],
          ),
        ],
        onChanged: (values) => setState(() => path = values.join(' / ')),
      ),
      Text(path),
    ],
  );
}
