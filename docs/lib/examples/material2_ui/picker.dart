import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 省市联动。
class M2PickerExample extends StatefulWidget {
  const M2PickerExample({super.key});

  @override
  State<M2PickerExample> createState() => _M2PickerExampleState();
}

class _M2PickerExampleState extends State<M2PickerExample> {
  String path = '浙江 / 杭州';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 10,
    children: [
      M2Picker<String>(
        columnLabels: const ['省份', '城市'],
        options: const [
          .new(
            value: '浙江',
            children: [
              .new(value: '杭州'),
              .new(value: '宁波'),
            ],
          ),
          .new(
            value: '江苏',
            children: [
              .new(value: '南京'),
              .new(value: '苏州'),
            ],
          ),
        ],
        onChanged: (values) => setState(() => path = values.join(' / ')),
      ),
      Text(path),
    ],
  );
}
