import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Browse folders in a split view.
class WinFilesExample extends StatefulWidget {
  const WinFilesExample({super.key});

  @override
  State<WinFilesExample> createState() => _WinFilesExampleState();
}

class _WinFilesExampleState extends State<WinFilesExample> {
  double width = 144;
  final tree = TreeController(
    selectedKey: 'Docs',
    expandedKeys: const ['Docs'],
    items: const [
      .new(
        value: 'Docs',
        label: 'Docs',
        children: [
          .new(value: 'Draft', label: 'Draft'),
          .new(value: 'Archive', label: 'Archive'),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    tree.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WinSplitView(
    extent: width,
    minimum: 84,
    minimumRemaining: 100,
    resetExtent: 144,
    onChanged: (v) => setState(() => width = v),
    pane: WinTree(controller: tree),
    child: ListenableBuilder(
      listenable: tree,
      builder: (_, _) {
        final folder = tree.selectedKey ?? 'Docs';
        return Column(
          children: [
            WinBreadcrumb(
              items: [
                .new(label: 'Docs', onPressed: () => tree.selectedKey = 'Docs'),
                if (folder != 'Docs')
                  .new(
                    label: '$folder',
                    onPressed: () => tree.selectedKey = folder,
                  ),
              ],
            ),
            Expanded(child: Center(child: Text('Folder: $folder'))),
          ],
        );
      },
    ),
  );
}
