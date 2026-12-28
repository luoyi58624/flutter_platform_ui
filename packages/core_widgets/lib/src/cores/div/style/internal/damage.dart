import 'package:flutter/rendering.dart';

import '../../../../foundation/benchmark_probe.dart';
import '../../render/hit_bounds.dart';
import '../engin/bit_mask.dart';
import '../engin/field_spec.dart';
import 'inheritance/inheritable_node.dart';
import 'inheritance/subtree_walker.dart';

/// damage 路由：cascade 后比较 committed vs target，按字段 damage 通道
/// 触发布局、绘制与语义更新，并向后代传播 inherit damage。
abstract final class DamageRouter {
  /// 传播栈内的提交只返回下一层差异；回调发起的新提交独立开始一次传播。
  static InheritedDelta? route({
    required RenderBox host,
    required FieldMask changedMask,
    required InheritableNode inheritableHost,
    FieldMask themeAnimationMask = FieldMask.empty,
    bool varsChanged = false,
    bool inWalk = false,
  }) {
    if (changedMask.isEmpty && !varsChanged) return null;
    if (changedMask.isNotEmpty) {
      if (FieldMask.and(changedMask, layoutAffectingMask).isNotEmpty) host.markNeedsLayout();
      if (FieldMask.and(changedMask, paintAffectingMask).isNotEmpty) host.markNeedsPaint();
      if (FieldMask.and(changedMask, hitBoundsAffectingPaintOnlyMask).isNotEmpty) {
        // 变换与裁剪不会重新布局，必须主动刷新子树语义，避免保留旧坐标或旧裁剪区。
        host.markNeedsSemanticsUpdate();
        final h = host;
        if (h is OverflowHitBounds) h.markHitBoundsDirty();
      }
    }

    final fields = changedMask.isEmpty ? FieldMask.empty : FieldMask.and(changedMask, inheritedFieldsMask);
    if (fields.isEmpty && !varsChanged) return null;
    assert(!varsChanged || ++BenchmarkProbe.varChildWalks > 0);
    final InheritedDelta delta = (
      source: inheritableHost,
      fields: fields,
      theme: themeAnimationMask.isEmpty ? .empty : .and(themeAnimationMask, fields),
      vars: varsChanged,
    );
    if (inWalk) return delta;
    assert(++BenchmarkProbe.propagateCount > 0);
    SubtreeWalker.walkWithState(inheritableHost, delta, (child, change) => child.reresolveFromInheritance(change));
    return null;
  }
}
