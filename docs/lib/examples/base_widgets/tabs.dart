import 'package:core_widgets/base_widgets.dart' show Tabs;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../cores/start.dart' show CoreExample;

/// Bare tabs with a disabled item.
@Preview(
  name: 'Bare tabs with a disabled item',
  group: 'Base widgets',
  size: .new(640, 224),
)
Widget baseTabs() => const CoreExample(child: BaseTabsExample());

/// Bare tabs with a disabled item.
class const BaseTabsExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return const SizedBox(
      height: 142,
      child: Tabs<int>(
        value: 1,
        tabStyle: .new(minWidth: 56),
        tabs: [
          .new(
            value: 1,
            label: 'Day',
            child: Center(child: Div(child: '8 tasks')),
          ),
          .new(
            value: 2,
            label: 'Week',
            child: Center(child: Div(child: '21 tasks')),
          ),
          .new(value: 3, label: 'Year', disabled: true),
        ],
      ),
    );
    // #endregion usage
  }
}
