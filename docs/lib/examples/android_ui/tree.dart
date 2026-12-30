import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;
import 'package:android_ui/android_ui.dart';

import 'start.dart' show AndroidStartExample;

/// Project tree.
@Preview(name: 'Project tree', group: 'Material 2', size: .new(640, 322))
Widget m2Tree() => const AndroidStartExample(child: AndroidTreeExample());

/// Expand or collapse the project tree.
class AndroidTreeExample extends HookWidget {
  const AndroidTreeExample({super.key});

  @override
  Widget build(BuildContext context) {
    // #region controller
    final project = useMemoized(
      () => TreeController(
        expandedKeys: const ['lib'],
        items: const [
          .new(
            value: 'lib',
            label: 'lib',
            children: [
              .new(value: 'main.dart', label: 'main.dart'),
              .new(value: 'app.dart', label: 'app.dart'),
            ],
          ),
          .new(
            value: 'test',
            label: 'test',
            children: [.new(value: 'app_test.dart', label: 'app_test.dart')],
          ),
        ],
      ),
    );
    useEffect(() => project.dispose, [project]);
    // #endregion controller

    // #region usage
    return Column(
      mainAxisSize: .min,
      children: [
        Wrap(
          children: [
            AndroidButton(
              variant: .text,
              child: 'Expand',
              onTap: (_) => project.expandAll(),
            ),
            AndroidButton(
              variant: .text,
              child: 'Collapse',
              onTap: (_) => project.collapseAll(),
            ),
          ],
        ),
        Flexible(child: AndroidTree(controller: project)),
      ],
    );
    // #endregion usage
  }
}
