import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// 草稿与预览。
class M2TabsExample extends StatefulWidget {
  const M2TabsExample({super.key});

  @override
  State<M2TabsExample> createState() => _M2TabsExampleState();
}

class _M2TabsExampleState extends State<M2TabsExample> {
  String text = '周六见！';

  @override
  Widget build(BuildContext context) => M2Tabs<int>(
    contentStyle: const .new(padding: .all(12)),
    tabs: [
      .new(
        value: 1,
        label: '草稿',
        child: M2Input.textarea(
          value: text,
          rows: 3,
          maxLength: 40,
          showWordLimit: true,
          onChanged: (v) => setState(() => text = v),
        ),
      ),
      .new(value: 2, label: '预览', child: Text(text.isEmpty ? '还没有内容' : text)),
    ],
  );
}
