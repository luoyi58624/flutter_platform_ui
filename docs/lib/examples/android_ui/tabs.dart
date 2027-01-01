import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Draft and preview.
@Preview(name: 'Draft and preview', group: 'Material 2', size: .new(640, 306))
Widget m2Tabs() => const AndroidStartExample(
  child: Div(
    style: .new(alignment: .topCenter),
    child: AndroidTabsExample(),
  ),
);

/// Edit and preview the same draft.
class AndroidTabsExample extends HookWidget {
  const AndroidTabsExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region usage
    final text = useState('See you Saturday!');

    return AndroidTabs<int>(
      contentStyle: const .new(padding: .all(12)),
      tabs: [
        .new(
          value: 1,
          label: 'Draft',
          child: Input.textarea(
            value: text.value,
            minLine: 3,
            maxLine: 3,
            maxLength: 40,
            themeData: AndroidInputThemeData(showWordLimit: true),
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
