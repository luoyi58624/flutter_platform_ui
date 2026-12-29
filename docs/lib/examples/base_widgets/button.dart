import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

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
