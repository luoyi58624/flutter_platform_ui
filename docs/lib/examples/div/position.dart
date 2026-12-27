import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

/// 切换对齐方式时，只改变 alignment。
class PositionExample extends StatelessWidget {
  const PositionExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['靠左', '居中', '靠右'], (index) {
        const positions = <Alignment>[.centerLeft, .center, .centerRight];
        return Div(
          style: .new(
            width: 240,
            height: 80,
            bgColor: const .new(0xffe3f0ff),
            color: const .new(0xff174b86),
            alignment: positions[index],
          ),
          child: 'Hello World',
        );
      });
}
