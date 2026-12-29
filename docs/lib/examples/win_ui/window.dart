import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Restore a note from the taskbar.
class WinWindowExample extends StatefulWidget {
  const WinWindowExample({super.key});

  @override
  State<WinWindowExample> createState() => _WinWindowExampleState();
}

class _WinWindowExampleState extends State<WinWindowExample> {
  final manager = WinWindowManager();

  void open() {
    manager.open(
      id: 'note',
      title: 'Notes',
      size: const .new(330, 200),
      minimumSize: const .new(200, 120),
      child: const WinTextEditor(wordWrap: true, placeholder: 'Type here...'),
    );
  }

  @override
  void dispose() {
    manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: WinWindowHost(
          manager: manager,
          background: const Div(style: .new(bgColor: .new(0xffdeebf8))),
        ),
      ),
      ListenableBuilder(
        listenable: manager,
        builder: (_, _) => WinTaskbar(
          leading: WinTaskButton(
            label: 'New note',
            onPressed: open,
            child: const WinIcon(.add),
          ),
          tasks: [
            for (final window in manager.windows)
              WinTaskButton(
                label: window.title,
                active: window.active,
                running: true,
                onPressed: window.active ? window.minimize : window.activate,
                child: const WinStockIcon(.text),
              ),
          ],
        ),
      ),
    ],
  );
}
