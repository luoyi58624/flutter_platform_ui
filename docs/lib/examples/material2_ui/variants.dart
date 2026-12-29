import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Button variants and semantic colors.
class const M2VariantsExample({super.key}) extends StatefulWidget {
  @override
  State<M2VariantsExample> createState() => _M2VariantsExampleState();
}

class _M2VariantsExampleState extends State<M2VariantsExample> {
  ThemeType type = .primary;
  String status = 'Pick an action';

  @override
  Widget build(BuildContext context) => Column(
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
              variant: color == type ? .flat : .outline,
              onPressed: () => setState(() => type = color),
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
              type: type,
              onTap: (_) =>
                  setState(() => status = '${type.name} / ${variant.name}'),
              child: variant.name,
            ),
        ],
      ),
      Text(status),
    ],
  );
}
