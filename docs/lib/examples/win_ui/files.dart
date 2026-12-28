import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 分栏浏览文件。
class WinFilesExample extends StatefulWidget {
  const WinFilesExample({super.key});

  @override
  State<WinFilesExample> createState() => _WinFilesExampleState();
}

class _WinFilesExampleState extends State<WinFilesExample> {
  double width = 144;
  final tree = TreeController(
    selectedKey: '文档',
    expandedKeys: const ['文档'],
    items: const [
      .new(
        value: '文档',
        label: '文档',
        children: [
          .new(value: '草稿', label: '草稿'),
          .new(value: '归档', label: '归档'),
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
        final folder = tree.selectedKey ?? '文档';
        return Column(
          children: [
            WinBreadcrumb(
              items: [
                .new(label: '文档', onPressed: () => tree.selectedKey = '文档'),
                if (folder != '文档') .new(label: '$folder', onPressed: () => tree.selectedKey = folder),
              ],
            ),
            Expanded(child: Center(child: Text('当前位置：$folder'))),
          ],
        );
      },
    ),
  );
}
