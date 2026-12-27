import '../internal/bit_mask.dart';
import '../../../../styles/style/resolved.dart';

/// 继承传播目标的抽象接口。
///
/// 解耦：让 `InheritancePropagator` 不依赖具体 `RenderDiv` 类型，方便测试
/// 和后续扩展。`RenderDiv` 实现此接口。
abstract class InheritableNode {
  /// 当前 commit 的 [ResolvedStyle]（含 cascade 输出）。
  ResolvedStyle? get committedResolvedStyle;

  /// 当前层显式声明的继承字段，用于传播剪枝。
  FieldMask get explicitlySetMask;

  /// 遍历直接的 [InheritableNode] 后代。
  ///
  /// 实现应跳过非 RenderDiv 类型的 child，继续递归找到下一层 RenderDiv。
  void visitInheritableChildren(void Function(InheritableNode child) visitor);

  /// 祖先变量表变化时向后代转发，实际样式节点重建自己的有效表。
  void reresolveVarsFromInheritance(ResolvedStyle? newParentResolved) {
    visitInheritableChildren((child) => child.reresolveVarsFromInheritance(newParentResolved));
  }

  /// 更新父快照；[changedMask] 为空时只记录快照，不求值也不向下传播。
  FieldMask reresolveFromInheritance(
    ResolvedStyle? newParentResolved,
    FieldMask changedMask, {
    FieldMask inheritedThemeAnimationMask = FieldMask.empty,
  });
}
