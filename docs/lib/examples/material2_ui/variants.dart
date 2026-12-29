import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:material2_ui/material2_ui.dart';

/// Button variants and semantic colors.
class const M2VariantsExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final type = useState<ThemeType>(.primary);
    final status = useState('Pick an action');

    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: .center,
          children: [
            for (final color in ThemeType.types)
              M2Tag(
                label: color.name,
                type: color,
                variant: color == type.value ? .flat : .outline,
                onPressed: () => type.value = color,
              ),
          ],
        ),
        Wrap(
          alignment: .center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final variant in ComponentVariant.values)
              M2Button(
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
  }
}
