import 'package:base_ui/base_ui.dart'
    show ElEvent, ElSelectionBehavior, ElSelectionHandle, ElSemantics, ElStyle, ElView;

import 'package:flutter/widgets.dart';

/// 仅为内核用例提供稳定尺寸的选区附属层，不依赖已删除的平台产品 UI。

class TestSelectionBehavior extends ElSelectionBehavior {
  const TestSelectionBehavior();

  @override
  ElSelectionHandle buildHandle(BuildContext context, TextSelectionHandleType type, double lineHeight, Color color) => (
    child: ColoredBox(key: const ValueKey('selection-handle-visual'), color: color),
    size: const Size(20, 20),
    anchor: const Offset(10, 0),
    hitRect: const Rect.fromLTWH(-6, -6, 32, 32),
  );

  @override
  Widget buildToolbar(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) => Row(
    key: const ValueKey('selection-toolbar-visual'),
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final item in items)
        ElView(
          style: const ElStyle(userSelect: .none),
          event: ElEvent(onTap: (_) => item.onPressed?.call()),
          semantics: ElSemantics(container: true, mergeDescendants: true, button: true, onTap: item.onPressed),
          child: SizedBox(
            width: 40,
            height: 32,
            child: ElView(
              child:
                  item.label ??
                  switch (item.type) {
                    ContextMenuButtonType.copy => '复制',
                    ContextMenuButtonType.cut => '剪切',
                    ContextMenuButtonType.paste => '粘贴',
                    ContextMenuButtonType.selectAll => '全选',
                    _ => item.type.name,
                  },
            ),
          ),
        ),
    ],
  );

  @override
  Widget buildContextMenu(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) =>
      buildToolbar(context, items, isAbove: isAbove);
}
