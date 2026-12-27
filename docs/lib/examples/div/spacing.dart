import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 浅紫色是外面的盒子，橙色是正在调整的卡片，白色是内容。
class SpacingExample extends StatelessWidget {
  const SpacingExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['无间距', '内边距', '外边距'], (index) {
        const gap = EdgeInsets.all(20);
        return Div(
          style: const Style(bgColor: Color(0xffe4defb)),
          child: Div(
            style: Style(
              bgColor: const Color(0xffffba78),
              padding: index == 1 ? gap : null,
              margin: index == 2 ? gap : null,
              border: const Border.all(
                borderWidth: 2,
                borderColor: Color(0xffb96420),
              ),
            ),
            child: const Div(
              style: Style(
                width: 152,
                height: 44,
                alignment: Alignment.center,
                bgColor: Color(0xfffffbf3),
                color: Color(0xff70330f),
              ),
              child: 'Hello World',
            ),
          ),
        );
      });
}
