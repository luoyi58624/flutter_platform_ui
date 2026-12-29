import 'package:core_widgets/cores.dart' show Div, Editable;
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

class const ScrollEditor({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Picker(
    const ['Long', 'Wrap'],
    (mode) => SizedBox(
      height: 208,
      child: Div(
        style: .new(
          borderRadius: .circular(10),
          bgColor: const .new(0xffeef5fd),
          color: const .new(0xff184878),
          padding: const .all(12),
        ),
        // #region usage
        child: Editable(
          softWrap: mode == 1,
          initialText: [
            for (var i = 1; i <= 100; i++)
              '$i    Cross the bridge, pass the park and the lighthouse, then stop outside the train station at the end of line $i.',
          ].join('\n'),
        ),
        // #endregion usage
      ),
    ),
  );
}
