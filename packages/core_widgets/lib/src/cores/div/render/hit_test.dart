part of 'render.dart';

/// 命中与抬手复核共用裁剪边界。交互决策由组合方提供，不在这里读事件声明。
@internal
extension DivHitGeometry on RenderDiv {
  bool _hitTestLocal(BoxHitTestResult result, Offset transformed) {
    final inside = _containsForHitTest(transformed);
    if (inside) {
      // 裁剪判断先于子命中；clipper 优先于圆角。
      final clipper = _committedResolved.box.clipPath;
      if (clipper != null) {
        if (!clipper.getClip(_paintBoxSize).contains(transformed - _boxOrigin)) return false;
      } else if (!_containsClipRRectForHitTest(transformed)) {
        return false;
      }
    } else if (!hitBoundsContains(transformed)) {
      return false;
    }
    final hitTarget = _hitTestChildrenGated(result, transformed) || (inside && hitTestSelf(transformed));
    if (hitTarget || inside && !_pointerEventsNone && hitBehavior == HitTestBehavior.translucent) {
      recordHit(result, transformed);
    }
    return hitTarget;
  }

  /// 自身是否不参与命中。只有 [PointerEvents.none] 仍允许后代恢复命中。
  ///
  /// 继承值经 cascade 落进 committed（未声明跟随最近 Div 祖先），hitTest 期
  /// 实时读取——无需任何 damage 通道，变化帧结束后 MouseTracker 重命中即生效。
  bool get _pointerEventsNone => switch (_committedResolved.inheritedBox.pointerEvents) {
    .none || .ignore => true,
    _ => false,
  };

  /// 子树命中入口（`pointer-events` 闸门）。
  bool _hitTestChildrenGated(BoxHitTestResult result, Offset position) {
    if (!_pointerEventsNone) return hitTestChildren(result, position: position);
    if (_committedResolved.inheritedBox.pointerEvents == .ignore) return false;
    final probe = BoxHitTestResult();
    if (!hitTestChildren(probe, position: position)) return false;
    var reEnabled = false;
    for (final entry in probe.path) {
      final target = entry.target;
      if (target is RenderDiv && !target._pointerEventsNone) {
        reEnabled = true;
        break;
      }
    }
    if (!reEnabled) return false;
    return hitTestChildren(result, position: position);
  }

  // 命中与抬手共用绘制边界。原点未偏移时直接检查尺寸，不为每次查询创建 Rect。
  bool _containsBox(Offset position) =>
      _boxOrigin == Offset.zero ? _paintBoxSize.contains(position) : _boxRect.contains(position);

  bool _containsForHitTest(Offset position) {
    if (_containsBox(position)) return true;
    // hover 入口区特判**与溢出命中边界协议并存，不可被其替代**：hover 位移
    // （onHover transform）后指针可能落在腾空的原盒区——那里已无视觉内容，
    // 协议按"画得出才点得到"不会覆盖；不保留原盒命中会形成
    // enter → 位移 → exit → 回位 → enter 的抖动环。
    final bounds = hoverEntryBounds;
    return bounds != null &&
        SchedulerBinding.instance.schedulerPhase == SchedulerPhase.postFrameCallbacks &&
        bounds.contains(position);
  }

  bool _containsClipRRectForHitTest(Offset position) {
    final box = _committedResolved.box;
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

  bool _tapBoundsContainsLocal(Offset local) {
    if (!_containsBox(local)) return false;
    final clipper = _committedResolved.box.clipPath;
    if (clipper != null) return clipper.getClip(_paintBoxSize).contains(local - _boxOrigin);
    return _containsClipRRectForHitTest(local);
  }
}
