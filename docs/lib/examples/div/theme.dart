import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Day and night.
@Preview(name: 'Day and night', group: 'Div', size: .new(640, 194))
Widget divTheme() => const ThemeExample();

/// Switch only this subtree to a dark theme.
class ThemeExample extends StatelessWidget {
  const ThemeExample({super.key});

  @override
  Widget build(BuildContext context) => Picker(const ['Day', 'Night'], (index) {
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
          builder: (context) => Div(
            child: Div.of(context).isDark ? 'Good night.' : 'Sunny morning.',
          ),
        ),
      ),
    );
  });
}
