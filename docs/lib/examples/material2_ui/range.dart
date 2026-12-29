import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Range selection and buffered playback.
class const M2RangeExample({super.key}) extends StatefulWidget {
  @override
  State<M2RangeExample> createState() => _M2RangeExampleState();
}

class _M2RangeExampleState extends State<M2RangeExample> {
  List<double> slice = [20, 65];

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 328,
    child: Column(
      mainAxisSize: .min,
      spacing: 16,
      children: [
        Text('Clip: ${slice.first.round()}s - ${slice.last.round()}s'),
        M2Slider<List<double>>.range(
          value: slice,
          step: 5,
          marks: true,
          disableSwap: true,
          valueLabelFormat: (v, _) => '${v.round()}s',
          onChanged: (v) => setState(() => slice = v),
        ),
        M2Progress(
          value: slice.first,
          buffer: slice.last,
          color: const .new(0xff16886d),
        ),
      ],
    ),
  );
}
