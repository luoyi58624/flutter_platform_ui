import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// A button without a skin.
@Preview(
  name: 'A button without a skin',
  group: 'Base widgets',
  size: .new(640, 136),
)
Widget baseButton() => const CoreExample(child: BaseButtonExample());

/// A button without a skin.
class const BaseButtonExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final count = useState(0);

    return Button(
      onTap: (_) => count.value++,
      child: 'Press me (${count.value})',
    );
    // #endregion usage
  }
}
