import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useState, useValueNotifier;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Local primary color.
@Preview(name: 'Local primary color', group: 'Material 2', size: .new(640, 320))
Widget m2Theme() => const AndroidStartExample(child: AndroidThemeExample());

/// One button theme shared by a base button, a flat button and an outlined group.
class const AndroidThemeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const themes = {
      'Lake': ButtonThemeData(
        minHeight: 36,
        rounded: 4,
        bgColor: .new(0xffd6f2f3),
        borderWidth: 1,
        borderColor: .new(0xff006b79),
      ),
      'Clay': ButtonThemeData(
        minHeight: 44,
        rounded: 12,
        bgColor: .new(0xffffe4d6),
        borderWidth: 2,
        borderColor: .new(0xffa74322),
      ),
      'Plum': ButtonThemeData(
        minHeight: 52,
        rounded: 26,
        bgColor: .new(0xfff3e0fa),
        borderWidth: 3,
        borderColor: .new(0xff723780),
      ),
    };
    final accent = useState('Lake');
    final enabled = useState(true);
    final buttons = themes[accent.value]!;
    void toggle(TapEventDetails _) => enabled.value = !enabled.value;

    return Column(
      mainAxisSize: .min,
      spacing: 4,
      children: [
        AccentPicker(
          options: themes.keys,
          selected: accent.value,
          onChanged: (value) => accent.value = value,
        ),
        Wrap(
          alignment: .center,
          crossAxisAlignment: .center,
          spacing: 8,
          children: [
            const Div(style: .new(fontSize: 12), child: 'Tokens.button'),
            Switch(value: enabled.value, onChanged: (v) => enabled.value = v),
          ],
        ),
        Div(
          style: .new(
            minHeight: 52,
            alignment: .center,
            vars: {
              ThemeType.primary: buttons.borderColor!,
              if (enabled.value) Tokens.button: buttons,
            },
          ),
          child: Wrap(
            alignment: .center,
            crossAxisAlignment: .center,
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 104,
                child: Button(onTap: toggle, child: 'Button'),
              ),
              Button(
                variant: .flat,
                style: const .new(width: 104, padding: .zero),
                onTap: toggle,
                child: 'Flat',
              ),
              ButtonGroup<int>.single(
                modelValue: useValueNotifier(1),
                children: const [
                  .new(value: 1, label: 'One'),
                  .new(value: 2, label: 'Two'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Choose a theme token without changing the surrounding app.
class const AccentPicker({
  super.key,
  required final Iterable<String> options,
  required final String selected,
  required final ValueChanged<String> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: .center,
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final name in options)
        Tag(
          label: name,
          style: .new(
            vars: {
              Tokens.tag: AndroidTagThemeData(
                variant: selected == name ? .flat : .outline,
              ),
            },
          ),
          onPressed: () => onChanged(name),
        ),
    ],
  );
}
// #endregion implementation
