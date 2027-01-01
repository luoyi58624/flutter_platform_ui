import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Button variants and semantic colors.
@Preview(
  name: 'Button variants and semantic colors',
  group: 'Material 2',
  size: .new(640, 400),
)
Widget m2Variants() =>
    const AndroidStartExample(child: AndroidVariantsExample());

/// Button variants and semantic colors.
class const AndroidVariantsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final type = useState<ThemeType>(.primary);
    final status = useState('Pick an action');

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        ColorTags(
          selected: type.value,
          onChanged: (color) => type.value = color,
        ),
        Wrap(
          alignment: .center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final variant in ComponentVariant.values)
              Button(
                variant: variant,
                type: type.value,
                onTap: (_) =>
                    status.value = '${type.value.name} / ${variant.name}',
                child: variant.name,
              ),
          ],
        ),
        Text(status.value),
      ],
    );
    // #endregion usage
  }
}

// #region implementation
/// Compare the available semantic colors with one selected tag.
class const ColorTags({
  super.key,
  required final ThemeType selected,
  required final ValueChanged<ThemeType> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    alignment: .center,
    children: [
      for (final color in ThemeType.types)
        Tag(
          label: color.name,
          style: .new(
            vars: {
              Tokens.tag: AndroidTagThemeData(
                type: color,
                variant: color == selected ? .flat : .outline,
              ),
            },
          ),

          onPressed: () => onChanged(color),
        ),
    ],
  );
}
// #endregion implementation
