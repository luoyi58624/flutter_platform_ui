import '../../../../../styles/style/resolved.dart';
import '../../engin/bit_mask.dart';

/// 一次提交给直接子级的全部继承变化。只在传播栈内传递，不挂在节点上。
typedef InheritedDelta = ({InheritableNode source, FieldMask fields, FieldMask theme, bool vars});

/// 继承传播目标；由直接子级提交后的真实差异决定是否继续下钻。
abstract class InheritableNode {
  /// 当前 commit 的 [ResolvedStyle]（含 cascade 输出）。
  ResolvedStyle? get committedResolvedStyle;

  /// 遍历直接的 [InheritableNode] 后代。
  ///
  /// 实现应跳过非 RenderDiv 类型的 child，继续递归找到下一层 RenderDiv。
  void visitInheritableChildren(void Function(InheritableNode child) visitor);

  /// 先更新父快照，再合并变量与字段。没有新的继承变化时返回 null 截断分支。
  InheritedDelta? reresolveFromInheritance(InheritedDelta change);
}
