import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Independent picker columns with a disabled option.
class const M2SegmentsExample({super.key}) extends StatefulWidget {
  @override
  State<M2SegmentsExample> createState() => _M2SegmentsExampleState();
}

class _M2SegmentsExampleState extends State<M2SegmentsExample> {
  List<String> slot = ['Mon', 'AM'];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      M2Picker<String>(
        visibleItemCount: 3,
        itemExtent: 42,
        value: slot,
        columns: const [
          [
            .new(value: 'Mon'),
            .new(value: 'Tue', disabled: true),
            .new(value: 'Wed'),
          ],
          [.new(value: 'AM'), .new(value: 'PM')],
        ],
        onChanged: (v) => setState(() => slot = v),
      ),
      Text(slot.join(' / ')),
    ],
  );
}
