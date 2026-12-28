import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 设置分组与互斥选项。
class WinOptionsExample extends StatefulWidget {
  const WinOptionsExample({super.key});

  @override
  State<WinOptionsExample> createState() => _WinOptionsExampleState();
}

class _WinOptionsExampleState extends State<WinOptionsExample> {
  bool expanded = true;
  bool copies = false;
  String mode = '本地';

  @override
  Widget build(BuildContext context) => WinGroupBox(
    title: '备份',
    child: Column(
      mainAxisSize: .min,
      children: [
        WinExpander(
          title: '备份位置',
          detail: mode,
          expanded: expanded,
          onChanged: (v) => setState(() => expanded = v),
          child: Wrap(
            children: [
              for (final name in ['本地', '云端'])
                WinRadio(label: name, value: mode == name, onChanged: (_) => setState(() => mode = name)),
            ],
          ),
        ),
        WinCheckbox(label: '保留上个版本', value: copies, onChanged: (v) => setState(() => copies = v)),
      ],
    ),
  );
}
