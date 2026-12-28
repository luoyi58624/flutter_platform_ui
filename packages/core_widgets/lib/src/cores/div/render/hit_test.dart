part of 'render.dart';

/// 命中与抬手复核共用裁剪边界。交互决策由组合方提供，不在这里读事件声明。
@internal
extension DivHitGeometry on RenderDiv {
  bool _hitTestLocal(BoxHitTestResult result, Offset transformed) {
    // 子项可以画出盒子，但不能扩大父盒的可交互范围。
    if (!_containsForHitTest(transformed) || !_containsClip(transformed)) return false;
    final hitTarget = hitTestChildren(result, position: transformed) || hitTestSelf(transformed);
    if (hitTarget || hitBehavior == .translucent) {
      recordHit(result, transformed);
    }
    return hitTarget;
  }

  // 命中与抬手共用绘制边界。原点未偏移时直接检查尺寸，不为每次查询创建 Rect。
  bool _containsBox(Offset position) =>
      _boxOrigin == Offset.zero ? _paintBoxSize.contains(position) : _boxRect.contains(position);

  bool _containsForHitTest(Offset position) {
    if (_containsBox(position)) return true;
    // 仅在帧后复核悬停时保留位移前的入口，避免 enter → 位移 → exit → 回位的循环。
    final bounds = hoverEntryBounds;
    return bounds != null &&
        SchedulerBinding.instance.schedulerPhase == SchedulerPhase.postFrameCallbacks &&
        bounds.contains(position);
  }

  // 命中和抬手复核遵循同一裁剪规则，自定义路径优先于圆角。
  bool _containsClip(Offset position) {
    final box = _committedResolved.box;
    final clipper = box.clipPath;
    if (clipper != null) return clipper.getClip(_paintBoxSize).contains(position - _boxOrigin);
    final clip = box.clipBehavior;
    if (clip == null || clip == Clip.none) return true;
    final outer = _boxRect;
    final radius = DivBoxPainter.effectiveBorderRadius(
      box,
      textDirection: _committedResolved.inheritedBox.direction ?? TextDirection.ltr,
    );
    if (radius == null || radius == BorderRadius.zero) return true;
    final contentRRect = DivBoxPainter.resolveContentRRect(outer, radius);
    return contentRRect.contains(position);
  }

  // 仅借用存储，每次都沿当前父链重算。绝不跨输入复用坐标或保留渲染节点。
  static final _tapPath = <RenderObject>[];
  static final _tapTransform = Matrix4.identity();

  /// 与 getTransformTo(null) 一样跳过根的物理像素变换。重入及自定义宿主仍用原实现。
  Offset? _tapTranslation() {
    final path = _tapPath;
    if (path.isNotEmpty || !managesSlots && runtimeType != RenderDiv) {
      return MatrixUtils.getAsTranslation(getTransformTo(null));
    }
    final root = owner!.rootNode!;
    try {
      for (RenderObject node = this; !identical(node, root); node = node.parent!) {
        path.add(node);
      }
      final matrix = _tapTransform..setIdentity();
      for (var i = path.length - 1; i > 0; i--) {
        path[i].applyPaintTransform(path[i - 1], matrix);
      }
      return MatrixUtils.getAsTranslation(matrix);
    } finally {
      path.clear();
    }
  }

  /// 移动和抬起时按当前绘制边界复核点击范围。
  bool containsGlobalPoint(Offset globalPosition) {
    if (!hasSize) return true;
    // globalToLocal 只走到父寻址空间，变换后的口径再补一次自身反变换，与 hitTest 的落点对齐。
    // 松手时可能已滚动或重挂，必须用当前变换；普通平移无需矩阵求逆和反投影。
    final shiftToRoot = _tapTranslation();
    final parentSpace = switch (shiftToRoot) {
      null => globalToLocal(globalPosition),
      Offset.zero => globalPosition,
      _ => globalPosition - shiftToRoot,
    };
    final shift = _pixelShift;
    final local = shift == Offset.zero ? parentSpace : parentSpace - shift;
    if (_tapBoundsContainsLocal(local)) return true;
    final transform = _boxTransform();
    if (transform == null) return false;
    final inverted = Matrix4.tryInvert(transform);
    // 矩阵退化时无从判定，按在范围内放行，宁可不熄按压态也不误杀点击。
    if (inverted == null) return true;
    return _tapBoundsContainsLocal(MatrixUtils.transformPoint(inverted, local));
  }

  bool _tapBoundsContainsLocal(Offset local) => _containsBox(local) && _containsClip(local);
}
