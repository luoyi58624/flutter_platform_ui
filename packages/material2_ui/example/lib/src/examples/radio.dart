import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 单选组只更新密度，预览区监听结果，不重建整个示例。
class RadioExample extends StatefulWidget {
  const RadioExample({super.key});

  @override
  State<RadioExample> createState() => _RadioExampleState();
}

class _RadioExampleState extends State<RadioExample> {
  final _height = ValueNotifier<double?>(56);

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '列表密度',
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        M2RadioGroup<double>(
          modelValue: _height,
          child: const Wrap(
            spacing: 16,
            children: [
              M2Radio<double>(value: 44, label: '紧凑', key: Key('compact')),
              M2Radio<double>(value: 56, label: '标准'),
              M2Radio<double>(value: 72, label: '宽松', key: Key('roomy')),
            ],
          ),
        ),
        const M2Divider(),
        ValueListenableBuilder<double?>(
          valueListenable: _height,
          builder: (_, height, _) => M2ListGroup(
            itemStyle: Style(minHeight: height),
            children: const [
              M2ListTile(key: Key('sample-row'), leading: Icons.folder, title: '旅行照片'),
              M2ListTile(leading: Icons.folder, title: '设计素材'),
              M2ListTile(leading: Icons.folder, title: '共享文档'),
            ],
          ),
        ),
      ],
    ),
  );
}
