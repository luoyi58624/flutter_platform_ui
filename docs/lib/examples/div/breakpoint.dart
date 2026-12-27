import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 相同窗口内，用局部宽度决定是否显示完整文案。
class BreakpointExample extends StatelessWidget {
  const BreakpointExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['窄卡片', '宽卡片'], (index) {
    return SizedBox(
      width: index == 0 ? 146 : 280,
      child: BreakpointProvider.container(
        data: const BreakpointData(xs: 180, sm: 300),
        child: Builder(
          builder: (context) => Div(
            style: Style(
              width: '100%',
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              borderRadius: BorderRadius.circular(12),
              bgColor: const Color(0xffdceee9),
              color: const Color(0xff144e45),
              xs: const Style(
                bgColor: Color(0xffe9e5ff),
                color: Color(0xff443486),
              ),
            ),
            child: context.xs ? '共 8 站' : '东湖路  →  市图书馆    ·    共 8 站',
          ),
        ),
      ),
    );
  });
}
