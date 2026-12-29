import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Edit and preview the same draft.
class M2TabsExample extends StatefulWidget {
  const M2TabsExample({super.key});

  @override
  State<M2TabsExample> createState() => _M2TabsExampleState();
}

class _M2TabsExampleState extends State<M2TabsExample> {
  String text = 'See you Saturday!';

  @override
  Widget build(BuildContext context) => M2Tabs<int>(
    contentStyle: const .new(padding: .all(12)),
    tabs: [
      .new(
        value: 1,
        label: 'Draft',
        child: M2Input.textarea(
          value: text,
          rows: 3,
          maxLength: 40,
          showWordLimit: true,
          onChanged: (v) => setState(() => text = v),
        ),
      ),
      .new(
        value: 2,
        label: 'Preview',
        child: Text(text.isEmpty ? 'Empty' : text),
      ),
    ],
  );
}
