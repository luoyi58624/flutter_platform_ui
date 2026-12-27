import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 相同尺寸和文案，对比边框、渐变、阴影。
class PaintExample extends StatelessWidget {
  const PaintExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['虚线框', '渐变', '阴影'], (index) {
        return Div(
          style: Style(
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 20),
            borderRadius: BorderRadius.circular(16),
            bgColor: const Color(0xffeff4ff),
            color: const Color(0xff303c6b),
            fontWeight: .w600,
            border: index == 0
                ? const Border.all(
                    borderColor: Color(0xff5664ad),
                    borderWidth: 2,
                    borderStyle: .dashed,
                  )
                : null,
            gradient: index == 1
                ? const LinearGradient(
                    angle: 110,
                    colors: [Color(0xffbcebe6), Color(0xffd8ceff)],
                  )
                : null,
            boxShadow: index == 2
                ? const [
                    BoxShadow(
                      color: Color(0x525666ab),
                      offset: Offset(0, 7),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          child: '周末通行证',
        );
      });
}
