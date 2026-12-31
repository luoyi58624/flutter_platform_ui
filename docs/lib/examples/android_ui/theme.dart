import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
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
      'Lake': Style(
        minHeight: 36,
        borderRadius: .all(.circular(4)),
        bgColor: .new(0xffd6f2f3),
        border: .all(borderWidth: 1, borderColor: .new(0xff006b79)),
      ),
      'Clay': Style(
        minHeight: 44,
        borderRadius: .all(.circular(12)),
        bgColor: .new(0xffffe4d6),
        border: .all(borderWidth: 2, borderColor: .new(0xffa74322)),
      ),
      'Plum': Style(
        minHeight: 52,
        borderRadius: .all(.circular(26)),
        bgColor: .new(0xfff3e0fa),
        border: .all(borderWidth: 3, borderColor: .new(0xff723780)),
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
            AndroidSwitch(
              value: enabled.value,
              onChanged: (v) => enabled.value = v,
            ),
          ],
        ),
        Div(
          style: .new(
            minHeight: 52,
            alignment: .center,
            vars: {
              ThemeType.primary: buttons.border!.borderTop.borderColor!,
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
              const AndroidButtonGroup<int>.single(
                value: 1,
                items: [
                  .new(value: 1, child: 'One'),
                  .new(value: 2, child: 'Two'),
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
        AndroidTag(
          label: name,
          variant: selected == name ? .flat : .outline,
          onPressed: () => onChanged(name),
        ),
    ],
  );
}
// #endregion implementation
