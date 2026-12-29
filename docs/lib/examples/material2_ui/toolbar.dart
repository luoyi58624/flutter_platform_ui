import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

/// Combine a floating toolbar with a custom panel.
class M2ToolbarExample extends StatefulWidget {
  const M2ToolbarExample({super.key});

  @override
  State<M2ToolbarExample> createState() => _M2ToolbarExampleState();
}

class _M2ToolbarExampleState extends State<M2ToolbarExample> {
  int size = 16;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 16,
    children: [
      M2FloatingToolbar(
        items: [
          .new(
            title: 'Smaller',
            disabled: size <= 12,
            onPressed: () => setState(() => size -= 2),
          ),
          .new(
            title: 'Zoom',
            disabled: size >= 24,
            onPressed: () => setState(() => size += 2),
          ),
        ],
      ),
      M2Dropdown(
        builder: (context) => M2Card(
          child: M2ListTile(
            title: 'Reset size',
            onTap: (_) {
              Popup.of(context).close();
              setState(() => size = 16);
            },
          ),
        ),
        child: Text(
          'Body · $size px ▾',
          style: .new(fontSize: size.toDouble()),
        ),
      ),
    ],
  );
}
