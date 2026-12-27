import 'package:core_widgets/flutter_widgets.dart' show Offset, ValueChanged;

import '../../base_widgets/data/tree/item.dart' show TreeItem;

/// 树的用户交互回调；直接调用控制器命令不会触发这些事件。
class TreeEvent {
  /// 创建树交互回调。
  const TreeEvent({this.onSelected, this.onExpansionChanged, this.onNodeTap, this.onNodeSecondaryTap});

  /// 用户切换选中节点。
  final ValueChanged<TreeItem>? onSelected;

  /// 用户展开或收起分支。
  final void Function(TreeItem node, bool expanded)? onExpansionChanged;

  /// 用户单击或使用 Enter、空格激活节点。
  final ValueChanged<TreeItem>? onNodeTap;

  /// 用户右键节点，先选中，再传出全局坐标供调用方显示菜单。
  final void Function(TreeItem node, Offset globalPosition)? onNodeSecondaryTap;
}
