part of 'core.dart';

const selectionHandleVisualKey = ValueKey('selection-handle-visual');
const selectionToolbarKey = ValueKey('selection-toolbar');

/// 文档与编辑器声明可提供的动作。菜单可以显示禁用项，工具条只显示可调用项。
class const SelectionActions({
  required final VoidCallback copy,
  required final VoidCallback selectAll,
  final VoidCallback? cut,
  final VoidCallback? paste,
  final ValueGetter<String?>? selectedText,
  final VoidCallback? dismiss,
  final ValueChanged<String>? replace,
  final bool canCopy = true,
  final bool canCut = true,
  final bool canPaste = true,
  final bool canSelectAll = true,
}) {
  Iterable<ContextMenuButtonType> get types sync* {
    if (cut != null) yield ContextMenuButtonType.cut;
    yield ContextMenuButtonType.copy;
    if (paste != null) yield ContextMenuButtonType.paste;
    yield ContextMenuButtonType.selectAll;
  }

  VoidCallback? command(ContextMenuButtonType type) => switch (type) {
    .cut when canCut => cut,
    .copy when canCopy => copy,
    .paste when canPaste => paste,
    .selectAll when canSelectAll => selectAll,
    _ => null,
  };
}
