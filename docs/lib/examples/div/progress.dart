import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 同一个进度条在两次声明之间过渡，不需要自己管理动画控制器。
class ProgressExample extends StatelessWidget {
  const ProgressExample({super.key});

  @override
  Widget build(BuildContext context) =>
      Picker(const ['20%', '60%', '100%'], (index) {
        const widths = ['20%', '60%', '100%'];
        return Div(
          style: Style(
            width: 300,
            bgColor: const Color(0xffe2e8ef),
            borderRadius: BorderRadius.circular(8),
            alignment: Alignment.centerLeft,
          ),
          child: Div(
            style: Style(
              width: widths[index],
              height: 16,
              borderRadius: BorderRadius.circular(8),
              bgColor: index == 2
                  ? const Color(0xff0c8871)
                  : const Color(0xff6653b6),
              transition: const [
                Transition.fields({
                  TransitionField.width,
                  TransitionField.bgColor,
                }, Duration(milliseconds: 500)),
              ],
            ),
          ),
        );
      });
}
