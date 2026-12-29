import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Override a theme token without changing the rest of the page.
class const M2ThemeExample({super.key}) extends StatefulWidget {
  @override
  State<M2ThemeExample> createState() => _M2ThemeState();
}

class _M2ThemeState extends State<M2ThemeExample> {
  static const colors = {
    'Lake': Color(0xff006b79),
    'Clay': Color(0xffa74322),
    'Plum': Color(0xff723780),
  };
  String accent = 'Lake';
  bool alerts = true;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 18,
    children: [
      Wrap(
        alignment: .center,
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final name in colors.keys)
            M2Tag(
              label: name,
              variant: accent == name ? .flat : .outline,
              onPressed: () => setState(() => accent = name),
            ),
        ],
      ),
      Div(
        style: .new(vars: {ThemeType.primary: colors[accent]!}),
        child: Wrap(
          alignment: .center,
          crossAxisAlignment: .center,
          spacing: 12,
          runSpacing: 8,
          children: [
            M2Switch(
              value: alerts,
              onChanged: (v) => setState(() => alerts = v),
            ),
            M2Button(
              type: .primary,
              onTap: (_) => setState(() => alerts = !alerts),
              child: alerts ? 'Mute' : 'Unmute',
            ),
          ],
        ),
      ),
    ],
  );
}
