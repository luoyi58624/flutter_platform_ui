import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';
import 'tag.dart';

/// 只挪动盒子里的标签，外框大小不变。
class PositionExample extends StatelessWidget {
  const PositionExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['靠左', '居中', '靠右'], (index) {
        const positions = [
          Alignment.centerLeft,
          Alignment.center,
          Alignment.centerRight,
        ];
        return Div(
          style: Style(
            width: 280,
            height: 72,
            padding: const EdgeInsets.all(16),
            bgColor: const Color(0xfff1f3f7),
            alignment: positions[index],
          ),
          child: const DeliveryTag(),
        );
      });
}
