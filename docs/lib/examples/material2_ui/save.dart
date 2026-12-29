import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Loading, disabled and full-width buttons.
class const M2SaveExample({super.key}) extends StatefulWidget {
  @override
  State<M2SaveExample> createState() => _M2SaveExampleState();
}

class _M2SaveExampleState extends State<M2SaveExample> {
  bool busy = false;
  int version = 0;

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    await Future<void>.delayed(const .new(milliseconds: 850));
    if (!mounted) return;
    setState(() {
      busy = false;
      version++;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        Text('Version $version'),
        M2Button(
          block: true,
          type: .primary,
          loading: busy,
          onTap: (_) => save(),
          child: 'Save draft',
        ),
        M2Button(
          block: true,
          variant: .outline,
          disabled: busy || version == 0,
          onTap: (_) => setState(() => version = 0),
          child: 'Reset',
        ),
      ],
    ),
  );
}
