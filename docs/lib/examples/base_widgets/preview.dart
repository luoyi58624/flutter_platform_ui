import 'package:core_widgets/base_widgets.dart' show Preview;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' as flutter show Preview;

import '../cores/start.dart' show CoreExample;

/// Swipe between plain pages.
@flutter.Preview(
  name: 'Swipe between plain pages',
  group: 'Base widgets',
  size: .new(640, 218),
)
Widget basePreview() => const CoreExample(child: BasePreviewExample());

/// Swipe between plain pages.
class const BasePreviewExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return SizedBox(
      height: 144,
      child: Preview(
        itemCount: 4,
        itemBuilder: (_, i) => Center(child: Div(child: 'Page ${i + 1} / 4')),
      ),
    );
    // #endregion usage
  }
}
