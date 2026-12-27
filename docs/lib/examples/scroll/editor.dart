import 'package:core_widgets/cores.dart' show Div, Editable;
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

class const ScrollEditor({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Picker(
    const ['保留长行', '自动换行'],
    (mode) => SizedBox(
      height: 208,
      child: Div(
        style: .new(
          borderRadius: .circular(10),
          bgColor: const .new(0xffeef5fd),
          color: const .new(0xff184878),
          padding: const .all(12),
        ),
        child: Editable(
          softWrap: mode == 1,
          initialText: [
            for (var i = 1; i <= 100; i++)
              '$i    从行首出发，向右走过小桥、长街和公园，越过河岸的灯塔，最后在车站门口停下。这里是第 $i 行的结尾。',
          ].join('\n'),
        ),
      ),
    ),
  );
}
