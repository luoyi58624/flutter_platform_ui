import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Search cities and select multiple travel modes.
class M2SelectExample extends StatefulWidget {
  const M2SelectExample({super.key});

  @override
  State<M2SelectExample> createState() => _M2SelectExampleState();
}

class _M2SelectExampleState extends State<M2SelectExample> {
  String? city;
  List<String> travel = [];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 14,
    children: [
      M2Select<String>(
        searchable: true,
        clearable: true,
        placeholder: 'Find a city',
        value: city,
        onChanged: (v) => setState(() => city = v),
        options: const [
          .new(value: 'Bath'),
          .new(value: 'Norwich'),
          .new(value: 'York'),
        ],
      ),
      M2Select<String>.multi(
        placeholder: 'Travel by',
        max: 2,
        values: travel,
        onValuesChanged: (v) => setState(() => travel = v),
        options: const [
          .new(value: 'Rail'),
          .new(value: 'Air'),
          .new(value: 'Car'),
        ],
      ),
      Text([city ?? 'Any city', ...travel].join(' · ')),
    ],
  );
}
