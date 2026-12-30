import 'package:core_widgets/base_widgets.dart'
    show Button, Tree, TreeController, TreeItem;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

import '../cores/start.dart' show CoreExample;

/// Styled tree with expand and collapse controls.
@Preview(
  name: 'Styled tree with expand and collapse controls',
  group: 'Base widgets',
  size: .new(640, 352),
)
Widget baseFolders() => const CoreExample(child: BaseFoldersExample());

/// Styled tree with expand and collapse controls.
class const BaseFoldersExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final tree = useMemoized(
      () => TreeController(expandedKeys: const ['Media'], items: _folders),
    );
    useEffect(() => tree.dispose, [tree]);

    return SizedBox(
      width: 352,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              Button(onTap: (_) => tree.expandAll(), child: 'Expand'),
              Button(onTap: (_) => tree.collapseAll(), child: 'Collapse'),
            ],
          ),
          FolderTree(controller: tree),
        ],
      ),
    );
    // #endregion usage
  }

  // #region folders
  static const _folders = <TreeItem>[
    .new(
      value: 'Media',
      children: [
        .new(value: 'Photos'),
        .new(value: 'Music'),
      ],
    ),
    .new(
      value: 'Cloud',
      children: [
        .new(value: 'Reports'),
        .new(value: 'Shared', disabled: true),
      ],
    ),
  ];
  // #endregion folders
}

// #region implementation
/// Indent nested folders and distinguish branches from leaves.
class const FolderTree({super.key, required final TreeController controller})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Tree(
    controller: controller,
    expandOnTap: true,
    style: const .new(
      height: 198,
      indent: 18,
      tree: .new(bgColor: .new(0xfff4f6fb), color: .new(0xff273e5f)),
      row: .new(
        onSelected: .new(bgColor: .new(0xffdbe8ff), color: .new(0xff244eaf)),
        onHover: .new(bgColor: .new(0xffeaf0fa)),
        onDisabled: .new(opacity: .45),
      ),
    ),
    builder: (_, node) => Div(
      style: .new(fontWeight: node.children.isEmpty ? .w400 : .w700),
      child: node.value,
    ),
  );
}
// #endregion implementation
