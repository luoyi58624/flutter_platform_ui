import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../picker.dart';

/// 只改变这一块的主题，不动页面外观。
class ThemeExample extends StatelessWidget {
  const ThemeExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['白天', '夜晚'], (index) {
    return ThemeModeProvider(
      data: ThemeModeData(
        brightness: index == 0 ? Brightness.light : Brightness.dark,
        duration: const Duration(milliseconds: 240),
      ),
      child: Div(
        style: Style(
          padding: const EdgeInsets.all(18),
          borderRadius: BorderRadius.circular(14),
          bgColor: const Color(0xfffce9c8),
          color: const Color(0xff64401e),
          onDark: const Style(
            bgColor: Color(0xff213454),
            color: Color(0xffd5e3fa),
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
