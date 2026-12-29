import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Preserve or recreate the inactive tab.
class const M2TabStateExample({super.key}) extends StatefulWidget {
  @override
  State<M2TabStateExample> createState() => _M2TabStateExampleState();
}

class _M2TabStateExampleState extends State<M2TabStateExample> {
  bool keep = true;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      M2Switch.tile(
        title: 'Keep draft',
        value: keep,
        onChanged: (v) => setState(() => keep = v),
      ),
      SizedBox(
        height: 176,
        child: M2Tabs<int>(
          keepAlive: keep,
          value: 0,
          tabs: const [
            .new(
              value: 0,
              label: 'Write',
              child: Padding(
                padding: .all(10),
                child: M2Input(placeholder: 'Type here'),
              ),
            ),
            .new(
              value: 1,
              label: 'Read',
              child: Center(child: Text('Switch back to Write')),
            ),
          ],
        ),
      ),
    ],
  );
}
