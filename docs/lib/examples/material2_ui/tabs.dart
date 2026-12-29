import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Edit and preview the same draft.
class M2TabsExample extends HookWidget {
  const M2TabsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final text = useState('See you Saturday!');

    return M2Tabs<int>(
      contentStyle: const .new(padding: .all(12)),
      tabs: [
        .new(
          value: 1,
          label: 'Draft',
          child: M2Input.textarea(
            value: text.value,
            rows: 3,
            maxLength: 40,
            showWordLimit: true,
            onChanged: (v) => text.value = v,
          ),
        ),
        .new(
          value: 2,
          label: 'Preview',
          child: Text(text.value.isEmpty ? 'Empty' : text.value),
        ),
      ],
    );
    // #endregion usage
  }
}
