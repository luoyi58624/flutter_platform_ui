import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 同一张票根围绕不同位置旋转。
class TransformExample extends StatelessWidget {
  const TransformExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['不旋转', '绕中心', '绕左边'], (
    index,
  ) {
    return Div(
      style: Style(
        width: 152,
        height: 54,
        alignment: Alignment.center,
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xff663c15),
        bgColor: const Color(0xffffda91),
        transform: Transform.rotate(index == 0 ? 0 : -0.23),
        transformOrigin: index == 2 ? Alignment.centerLeft : Alignment.center,
      ),
      child: 'A 区  ·  12 排 6 座',
    );
  });
}
