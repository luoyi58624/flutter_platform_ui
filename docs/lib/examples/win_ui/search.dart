import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 搜索建议与命令行。
class WinSearchExample extends StatefulWidget {
  const WinSearchExample({super.key});

  @override
  State<WinSearchExample> createState() => _WinSearchExampleState();
}

class _WinSearchExampleState extends State<WinSearchExample> {
  static const files = ['计划.txt', '计划书.pdf', '封面.png'];
  String result = '尚未选择';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      WinSearchBox<String>(
        placeholder: '输入「计划」',
        suggestions: (query) => [
          for (final file in files)
            if (file.contains(query)) .new(value: file),
        ],
        onSelected: (v) => setState(() => result = v),
        onSubmitted: (v) => setState(() => result = v),
      ),
      WinTextBlock(result, selectable: true),
      WinCommandLine(
        prompt: '查找 > ',
        complete: (v) => files.where((file) => file.startsWith(v)),
        onCommand: (v) => setState(() => result = files.contains(v) ? v : '找不到该文件'),
      ),
    ],
  );
}
