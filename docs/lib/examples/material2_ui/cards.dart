import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Outlined, raised and selectable cards.
class const M2CardsExample({super.key}) extends StatefulWidget {
  @override
  State<M2CardsExample> createState() => _M2CardsExampleState();
}

class _M2CardsExampleState extends State<M2CardsExample> {
  String plan = 'Basic';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 282,
    child: Column(
      mainAxisSize: .min,
      spacing: 14,
      children: [
        for (final name in ['Basic', 'Studio'])
          M2Card(
            variant: plan == name ? .base : .outline,
            selected: plan == name,
            onTap: (_) => setState(() => plan = name),
            style: const .new(padding: .all(16)),
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Text(name),
                Text(
                  plan == name ? 'Selected' : 'Choose',
                  style: .new(fontWeight: plan == name ? .w700 : .w400),
                ),
              ],
            ),
          ),
        M2Button(
          type: .primary,
          child: 'Use $plan',
          onTap: (_) => M2Toast.show(context, '$plan selected'),
        ),
      ],
    ),
  );
}
