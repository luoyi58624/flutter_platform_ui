import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../picker.dart';

/// 只改变这一块的主题，不动页面外观。
class ThemeExample extends StatelessWidget {
  const ThemeExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['白天', '夜晚'], (index) {
    return ThemeModeProvider(
      data: .new(
        brightness: index == 0 ? .light : .dark,
        duration: const .new(milliseconds: 240),
      ),
      child: Div(
        style: .new(
          padding: const .all(18),
          borderRadius: .circular(14),
          bgColor: const .new(0xfffce9c8),
          color: const .new(0xff64401e),
          onDark: const .new(
            bgColor: .new(0xff213454),
            color: .new(0xffd5e3fa),
          ),
        ),
        child: Builder(
          builder: (context) =>
              Div(child: Div.of(context).isDark ? '晚安，明天见。' : '早上好，今天晴。'),
        ),
      ),
    );
  });
}
