import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../scroll/internal/viewport.dart' show ScrollViewport;

/// 将内容的本地视口投影到全局并与所有祖先裁剪求交；布局未就绪时返回空值。
Rect? selectionVisibleViewport(RenderBox source, Rect localViewport) {
  if (!source.attached || !source.hasSize || !localViewport.isFinite) return null;
  for (RenderObject? node = source; node != null; node = node.parent) {
    if (!node.attached || node is RenderBox && !node.hasSize) return null;
  }
  var viewport = MatrixUtils.transformRect(source.getTransformTo(null), localViewport);
  if (!viewport.isFinite) return null;
  return selectionClipToAncestors(source, viewport);
}

/// 将已有的全局视口与指定内容节点的祖先裁剪求交。
Rect? selectionClipToAncestors(RenderObject source, Rect globalViewport) {
  if (!source.attached || !globalViewport.isFinite) return null;
  var viewport = globalViewport;
  RenderObject child = source;
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (!parent.attached || parent is RenderBox && !parent.hasSize) return null;
    if (!parent.paintsChild(child)) return Rect.zero;
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      final globalClip = MatrixUtils.transformRect(parent.getTransformTo(null), clip);
      if (!globalClip.isFinite) return null;
      viewport = viewport.intersect(globalClip);
      if (viewport.isEmpty) return Rect.zero;
    }
    child = parent;
  }
  return viewport;
}

/// 内容几何依赖的祖先滚动通知；订阅与解除统一由选择会话管理。
Set<Listenable> selectionScrollDependencies(RenderObject source) {
  final result = Set<Listenable>.identity();
  for (RenderObject? node = source; node != null; node = node.parent) {
    final dependency = switch (node) {
      ScrollViewport(:final scrollOffsetListenable) => scrollOffsetListenable,
      RenderViewportBase(:final offset) => offset,
      _ => null,
    };
    if (dependency != null) result.add(dependency);
  }
  return result;
}
