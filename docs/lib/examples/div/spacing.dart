import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

/// 浅紫色是外面的盒子，橙色是正在调整的卡片，白色是内容。
class SpacingExample extends StatelessWidget {
  const SpacingExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['无间距', '内边距', '外边距'], (index) {
        const EdgeInsets gap = .all(20);
        return Div(
          style: const .new(bgColor: .new(0xffe4defb)),
          child: Div(
            style: .new(
              bgColor: const .new(0xffffba78),
              padding: index == 1 ? gap : null,
              margin: index == 2 ? gap : null,
              border: const .all(
                borderWidth: 2,
                borderColor: .new(0xffb96420),
              ),
            ),
            child: const Div(
              style: .new(
                width: 152,
                height: 44,
                alignment: .center,
                bgColor: .new(0xfffffbf3),
                color: .new(0xff70330f),
              ),
              child: 'Hello World',
            ),
          ),
        );
      });
}
