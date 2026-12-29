import 'package:core_widgets/base_widgets.dart' show Badge, Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Numeric, text and dot badges.
class const BaseBadgeExample({super.key}) extends StatefulWidget {
  @override
  State<BaseBadgeExample> createState() => _BaseBadgeExampleState();
}

class _BaseBadgeExampleState extends State<BaseBadgeExample> {
  int count = 9;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 26,
    children: [
      Wrap(
        spacing: 22,
        crossAxisAlignment: .center,
        children: [
          Badge(
            bgColor: const .new(0xffb83556),
            value: count,
            max: 9,
            showZero: false,
            child: const Div(child: 'Inbox'),
          ),
          Badge(
            bgColor: const .new(0xff087565),
            isDot: true,
            hidden: count == 0,
            child: const Div(child: 'Feed'),
          ),
          const Badge(bgColor: .new(0xff5742bb), value: 'Beta'),
        ],
      ),
      Wrap(
        spacing: 22,
        children: [
          Button(onTap: (_) => setState(() => count++), child: 'Add'),
          Button(onTap: (_) => setState(() => count = 0), child: 'Read all'),
        ],
      ),
    ],
  );
}
