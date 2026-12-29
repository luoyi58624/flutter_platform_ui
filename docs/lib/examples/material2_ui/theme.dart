import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Override a theme token without changing the rest of the page.
class const M2ThemeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    const colors = {
      'Lake': Color(0xff006b79),
      'Clay': Color(0xffa74322),
      'Plum': Color(0xff723780),
    };
    final accent = useState('Lake');
    final alerts = useState(true);

    return Column(
      mainAxisSize: .min,
      spacing: 18,
      children: [
        AccentPicker(
          options: colors.keys,
          selected: accent.value,
          onChanged: (value) => accent.value = value,
        ),
        Div(
          style: .new(vars: {ThemeType.primary: colors[accent.value]!}),
          child: Wrap(
            alignment: .center,
            crossAxisAlignment: .center,
            spacing: 12,
            runSpacing: 8,
            children: [
              M2Switch(value: alerts.value, onChanged: (v) => alerts.value = v),
              M2Button(
                type: .primary,
                onTap: (_) => alerts.value = !alerts.value,
                child: alerts.value ? 'Mute' : 'Unmute',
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
        M2Tag(
          label: name,
          variant: selected == name ? .flat : .outline,
          onPressed: () => onChanged(name),
        ),
    ],
  );
}
// #endregion implementation
