import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 搜索城市与多选交通方式。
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
        placeholder: '搜索城市',
        value: city,
        onChanged: (v) => setState(() => city = v),
        options: const [
          .new(value: '杭州'),
          .new(value: '苏州'),
          .new(value: '广州'),
        ],
      ),
      M2Select<String>.multi(
        placeholder: '选择交通方式',
        max: 2,
        values: travel,
        onValuesChanged: (v) => setState(() => travel = v),
        options: const [
          .new(value: '高铁'),
          .new(value: '飞机'),
          .new(value: '自驾'),
        ],
      ),
      Text([city ?? '未选城市', ...travel].join(' · ')),
    ],
  );
}
