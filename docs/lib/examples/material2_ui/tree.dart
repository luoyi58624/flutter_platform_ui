import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;
import 'package:material2_ui/material2_ui.dart';

import 'start.dart' show M2StartExample;

/// Project tree.
@Preview(name: 'Project tree', group: 'Material 2', size: .new(640, 322))
Widget m2Tree() => const M2StartExample(child: M2TreeExample());

/// Expand or collapse the project tree.
class M2TreeExample extends HookWidget {
  const M2TreeExample({super.key});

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
            M2Button(
              variant: .text,
              child: 'Expand',
              onTap: (_) => project.expandAll(),
            ),
            M2Button(
              variant: .text,
              child: 'Collapse',
              onTap: (_) => project.collapseAll(),
            ),
          ],
        ),
        Flexible(child: M2Tree(controller: project)),
      ],
    );
    // #endregion usage
  }
}
