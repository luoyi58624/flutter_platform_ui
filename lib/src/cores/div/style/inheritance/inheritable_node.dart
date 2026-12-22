import '../internal/bit_mask.dart';
import '../resolved/style.dart';

/// 继承传播目标的抽象接口。
///
/// 解耦：让 `InheritancePropagator` 不依赖具体 `ElRenderView` 类型，方便测试
/// 和后续扩展。`ElRenderView` 实现此接口。
abstract class InheritableNode {
  /// 当前 commit 的 [ElResolvedStyle]（含 cascade 输出）。
  ElResolvedStyle? get committedResolvedStyle;

  /// 当前层显式声明的继承字段，用于传播剪枝。
  FieldMask get explicitlySetMask;

  /// 遍历直接的 [InheritableNode] 后代。
  ///
  /// 实现应跳过非 ElRenderView 类型的 child，继续递归找到下一层 ElRenderView。
  void visitInheritableChildren(void Function(InheritableNode child) visitor);

  /// 祖先变量表变化时向后代转发，实际样式节点重建自己的有效表。
  void reresolveVarsFromInheritance(ElResolvedStyle? newParentResolved) {
    visitInheritableChildren((child) => child.reresolveVarsFromInheritance(newParentResolved));
  }

  /// 重新 cascade 自身（祖先 inherited 字段变化触发）。
  FieldMask reresolveFromInheritance(
    ElResolvedStyle? newParentResolved,
    FieldMask changedMask, {
    FieldMask inheritedThemeAnimationMask = FieldMask.empty,
  });
}
