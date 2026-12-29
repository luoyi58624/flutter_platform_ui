import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useListenableSelector, useMemoized, useState;
import 'package:win_ui/win_ui.dart';

import 'start.dart' show WinStartExample;

/// File browser.
@Preview(name: 'File browser', group: 'Windows', size: .new(640, 350))
Widget winFiles() => const WinStartExample(child: WinFilesExample());

/// Browse folders in a split view.
class WinFilesExample extends HookWidget {
  const WinFilesExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region controller
    final width = useState<double>(144);
    final tree = useMemoized(
      () => TreeController(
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
      ),
    );
    useEffect(() => tree.dispose, [tree]);
    // #endregion controller

    // #region usage
    return WinSplitView(
      extent: width.value,
      minimum: 84,
      minimumRemaining: 100,
      resetExtent: 144,
      onChanged: (v) => width.value = v,
      pane: WinTree(controller: tree),
      child: FolderPath(tree: tree),
    );
    // #endregion usage
  }
}

// #region implementation
/// Rebuild only the path and content when selection changes.
class const FolderPath({super.key, required final TreeController tree})
    extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final folder = useListenableSelector(
      tree,
      () => tree.selectedKey ?? 'Docs',
    );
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
  }
}
// #endregion implementation
