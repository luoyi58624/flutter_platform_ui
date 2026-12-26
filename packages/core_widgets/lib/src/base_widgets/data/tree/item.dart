import 'package:flutter/foundation.dart' show immutable;

/// 树节点的数据。选中和展开状态由控制器按 [value] 维护，不随节点实例更换而丢失。
@immutable
class TreeItem {
  /// 创建树节点。省略 [children] 即为叶子节点。
  const TreeItem({
    required this.value,
    this.label,
    this.leading,
    this.children = const [],
    this.disabled = false,
    this.semanticLabel,
  });

  /// 在整棵树中唯一且稳定的标识，不依赖标签或节点位置。
  final Object value;

  /// 行内容构建器未提供内容时显示的标签。
  final Object? label;

  /// 标签前的内容，支持 `IconData` 或 `Widget`。
  final Object? leading;

  /// 禁用用户点击、展开和键盘选择；控制器仍可设置其选中或展开状态。
  final bool disabled;

  /// 自定义内容的读屏名称；省略时自动读取字符串或数字 label，不朗读图标对象。
  final String? semanticLabel;

  /// 按显示顺序排列的子节点。交给控制器后请勿原地修改，更新时替换根节点列表。
  final List<TreeItem> children;
}
