import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:flutter/widgets.dart';

import '../picker.dart';

class const ScrollSingle({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Picker(const ['两行文字', '十六行文字'], (mode) {
    final text = [for (var i = 1; i <= (mode == 0 ? 2 : 16); i++) '这是第 $i 行']
        .join('\n');

    // #region body
    return ConstrainedBox(
      constraints: const .new(maxHeight: 160),
      child: Scroll.single(
        child: Div(
          style: const .new(
            padding: .all(16),
            bgColor: .new(0xffedf5ff),
            color: .new(0xff184878),
            fontSize: 16,
          ),
          child: text,
        ),
      ),
    );
    // #endregion body
  });
}
