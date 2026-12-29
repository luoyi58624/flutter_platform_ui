import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// A text-only switch.
class const BaseSwitchExample({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    return Switch(
      builder: (context, _) =>
          Div(child: Div.of(context).isSelected ? 'On' : 'Off'),
    );
    // #endregion usage
  }
}
