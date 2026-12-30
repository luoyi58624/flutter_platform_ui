import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 省市级联只提交有效路径，禁用候选不会成为默认值。
class PickerExample extends StatefulWidget {
  const PickerExample({super.key});
  @override
  State<PickerExample> createState() => _PickerExampleState();
}

class _PickerExampleState extends State<PickerExample> {
  static const _cities = {
    '浙江': ['杭州', '宁波', '舟山', '绍兴', '嘉兴', '金华', '温州'],
    '四川': ['成都', '乐山', '绵阳', '宜宾', '自贡', '雅安'],
    '福建': ['厦门', '泉州', '福州', '漳州', '莆田', '南平'],
    '江苏': ['南京', '苏州', '无锡', '常州', '扬州', '镇江'],
    '山东': ['济南', '青岛', '烟台', '威海', '潍坊', '日照'],
    '云南': ['昆明', '大理', '丽江', '普洱', '曲靖', '保山'],
  };

  static final _options = [
    for (final entry in _cities.entries)
      PickerOption(
        value: entry.key,
        children: [
          for (final city in entry.value)
            if (city == '舟山')
              PickerOption(value: city, label: '舟山暂停', semanticLabel: '舟山，暂停预订', disabled: true)
            else
              PickerOption(value: city),
        ],
      ),
  ];
  String _path = '浙江 / 杭州';

  @override
  Widget build(BuildContext context) => MyCard(
    title: '省市联动',
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        AndroidPicker<String>(
          columnLabels: ['省份', '目的地'],
          options: _options,
          onChanged: (values) => setState(() => _path = values.join(' / ')),
        ),
        Div(child: '目的地：$_path'),
      ],
    ),
  );
}
