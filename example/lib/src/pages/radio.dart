import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'example_page.dart';

/// 同一个带文字的单选框，独立使用时自由切换，放进分组时互斥。
class RadioPage extends StatefulWidget {
  const RadioPage({super.key});

  @override
  State<RadioPage> createState() => _RadioPageState();
}

class _RadioPageState extends State<RadioPage> {
  String? _density = '标准';

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '单选框',
    child: Scroll(
      children: [
        Padding(
          padding: const .all(24),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 12,
            children: [
              Text('独立使用', style: .new(fontWeight: .w600)),
              Radio.toggle(label: '记住我的选择'),
              Divider(),
              Text('分组单选 · 布局密度', style: .new(fontWeight: .w600)),
              RadioGroup<String>(
                value: _density,
                onChanged: (value) => setState(() => _density = value),
                child: const Wrap(
                  spacing: 20,
                  children: [
                    Radio(value: '紧凑', label: '紧凑'),
                    Radio(value: '标准', label: '标准'),
                    Radio(value: '宽松', label: '宽松'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
