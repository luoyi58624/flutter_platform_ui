import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 文件名、格式与质量。
class WinFieldsExample extends StatefulWidget {
  const WinFieldsExample({super.key});

  @override
  State<WinFieldsExample> createState() => _WinFieldsExampleState();
}

class _WinFieldsExampleState extends State<WinFieldsExample> {
  String name = '封面';
  String format = 'jpg';
  num? quality = 85;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      WinInput(value: name, placeholder: '文件名', clearable: true, onChanged: (v) => setState(() => name = v)),
      WinComboBox<String>(
        value: format,
        options: const [
          .new(value: 'jpg'),
          .new(value: 'webp'),
        ],
        onChanged: (v) {
          if (v != null) setState(() => format = v);
        },
      ),
      WinNumberBox(
        value: quality,
        min: 1,
        max: 100,
        precision: 0,
        step: 5,
        unit: '%',
        onChanged: (v) => setState(() => quality = v),
      ),
      Text(
        name.isEmpty || quality == null ? '请补全导出选项' : '$name.$format · $quality%',
        style: const .new(maxLines: 1, textOverflow: .ellipsis),
      ),
    ],
  );
}
