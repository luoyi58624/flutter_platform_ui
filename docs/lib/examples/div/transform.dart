import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

/// 同一张票根围绕不同位置旋转。
class TransformExample extends StatelessWidget {
  const TransformExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['不旋转', '绕中心', '绕左边'], (
    index,
  ) {
    return Div(
      style: .new(
        width: 152,
        height: 54,
        alignment: .center,
        borderRadius: .circular(12),
        color: const .new(0xff663c15),
        bgColor: const .new(0xffffda91),
        transform: .rotate(index == 0 ? 0 : -0.23),
        transformOrigin: index == 2 ? .centerLeft : .center,
      ),
      child: 'A 区  ·  12 排 6 座',
    );
  });
}
