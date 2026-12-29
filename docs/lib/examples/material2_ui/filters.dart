import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Style a live text sample with a multi-select group.
class const M2FiltersExample({super.key}) extends StatefulWidget {
  @override
  State<M2FiltersExample> createState() => _M2FiltersExampleState();
}

class _M2FiltersExampleState extends State<M2FiltersExample> {
  List<String> flags = ['Bold'];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 20,
    children: [
      M2ButtonGroup<String>.multi(
        values: flags,
        onValuesChanged: (v) => setState(() => flags = v),
        items: const [
          .new(value: 'Bold', child: 'B'),
          .new(value: 'Blue', child: 'A'),
          .new(value: 'Large', child: 'A+'),
        ],
      ),
      Text(
        'Design notes',
        style: .new(
          fontSize: flags.contains('Large') ? 24 : 17,
          fontWeight: flags.contains('Bold') ? .w700 : .w400,
          color: flags.contains('Blue') ? const .new(0xff3481ea) : null,
        ),
      ),
    ],
  );
}
