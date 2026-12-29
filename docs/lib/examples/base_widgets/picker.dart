import 'package:core_widgets/base_widgets.dart' show Picker;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Link two columns and skip unavailable choices.
class const BasePickerExample({super.key}) extends StatefulWidget {
  @override
  State<BasePickerExample> createState() => _BasePickerExampleState();
}

class _BasePickerExampleState extends State<BasePickerExample> {
  String path = 'UK / Bath';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 314,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Picker<String>(
          itemExtent: 38,
          visibleItemCount: 3,
          columnLabels: const ['Region', 'City'],
          options: const [
            .new(
              value: 'UK',
              children: [
                .new(value: 'Bath'),
                .new(value: 'York'),
                .new(value: 'Ely', disabled: true),
              ],
            ),
            .new(
              value: 'US',
              children: [
                .new(value: 'Boston'),
                .new(value: 'Austin'),
              ],
            ),
          ],
          itemStyle: .new(
            borderRadius: .circular(8),
            onSelected: const .new(
              bgColor: .new(0xffdbf4e9),
              color: .new(0xff086457),
              fontWeight: .w600,
            ),
          ),
          onChanged: (v) => setState(() => path = v.join(' / ')),
        ),
        Div(child: path),
      ],
    ),
  );
}
