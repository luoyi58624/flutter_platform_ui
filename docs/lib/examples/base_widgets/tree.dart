import 'package:core_widgets/base_widgets.dart' show Tree, TreeController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import '../cores/start.dart' show CoreExample;

/// Expand branches with plain tree rows.
@Preview(
  name: 'Expand branches with plain tree rows',
  group: 'Base widgets',
  size: .new(640, 236),
)
Widget baseTree() => const CoreExample(child: BaseTreeExample());

/// Expand branches with plain tree rows.
class const BaseTreeExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final tree = useMemoized(
      () => TreeController(
        items: const [
          .new(
            value: 'src',
            children: [
              .new(value: 'main.dart'),
              .new(value: 'theme.dart'),
            ],
          ),
          .new(value: 'README.md'),
        ],
      ),
    );
    useEffect(() => tree.dispose, [tree]);

    return Tree(
      controller: tree,
      expandOnTap: true,
      style: const .new(height: 160),
      builder: (_, item) => Div(child: item.value),
    );
    // #endregion usage
  }
}
