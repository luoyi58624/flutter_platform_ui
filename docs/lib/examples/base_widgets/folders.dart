import 'package:core_widgets/base_widgets.dart'
    show Button, Tree, TreeController;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized;

/// Styled tree with expand and collapse controls.
class const BaseFoldersExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final tree = useMemoized(
      () => TreeController(
        expandedKeys: const ['Media'],
        items: const [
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
        ],
      ),
    );
    useEffect(() => tree.dispose, [tree]);

    return SizedBox(
      width: 352,
      child: Column(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Wrap(
            spacing: 22,
            children: [
              Button(onTap: (_) => tree.expandAll(), child: 'Expand'),
              Button(onTap: (_) => tree.collapseAll(), child: 'Collapse'),
            ],
          ),
          Tree(
            controller: tree,
            expandOnTap: true,
            style: const .new(
              height: 198,
              indent: 18,
              tree: .new(bgColor: .new(0xfff4f6fb), color: .new(0xff273e5f)),
              row: .new(
                onSelected: .new(
                  bgColor: .new(0xffdbe8ff),
                  color: .new(0xff244eaf),
                ),
                onHover: .new(bgColor: .new(0xffeaf0fa)),
                onDisabled: .new(opacity: .45),
              ),
            ),
            builder: (_, node) => Div(
              style: .new(fontWeight: node.children.isEmpty ? .w400 : .w700),
              child: node.value,
            ),
          ),
        ],
      ),
    );
  }
}
