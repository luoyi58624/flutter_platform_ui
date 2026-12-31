import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// Jump to a position in the demo.
class const Jump({
  super.key,
  required final String label,
  required final VoidCallback run,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 12, vertical: 8),
      borderRadius: .circular(8),
      color: const .new(0xffffffff),
      bgColor: const .new(0xff087565),
      cursor: SystemMouseCursors.click,
      onTap: const .new(opacity: .75),
    ),
    event: .new(
      config: const .new(keyboardActivation: .button),
      onTap: (_) => run(),
    ),
    semantics: .new(button: true, label: label, onTap: run),
    child: label,
  );
}
