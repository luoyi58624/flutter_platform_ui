import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

class const ScrollSingle({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Picker(const ['2 lines', '16 lines'], (mode) {
        final text = [for (var i = 1; i <= (mode == 0 ? 2 : 16); i++) 'Line $i']
            .join('\n');

        // #region body
        return Div(
          style: const .new(maxHeight: 160),
          child: Scroll(
            children: [
              Div(
                style: const .new(
                  padding: .all(16),
                  bgColor: .new(0xffedf5ff),
                  color: .new(0xff184878),
                  fontSize: 16,
                ),
                child: text,
              ),
            ],
          ),
        );
        // #endregion body
      });
}
