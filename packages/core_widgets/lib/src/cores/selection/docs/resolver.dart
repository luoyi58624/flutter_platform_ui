part of 'index.dart';

/// 指针在文档中的落点：成员、偏移、成员本地坐标，以及是否真正落在成员内容上。
class const SelectionPointHit(
  final SelectionParticipant participant,
  final int offset,
  final Offset local, {
  required final bool inside,
  required final int vertical,
});

/// 文档取点（浏览器 positionForPoint 语义）：渲染树逐层下降，必要时平铺寻找最近成员。
///
/// 结果只取决于当前点与当前几何，与拖动路径无关；拖选、滚动同步和句柄共用。
class SelectionResolver(final RenderSelectionView root, final SelectionRegistry registry) {
  // 以标记子节点列表的身份保留上次查找的位置。列表重建后自然冷启动，每次取点重新读取几何。
  final _flexSearchHints = Expando<int>();

  /// 取点累计计算过矩形的节点数，性能守卫测试读取。
  @visibleForTesting
  int debugVisitCount = 0;

  static const double _edgeTolerance = 0.5;
  static const double _rtlLineEndTolerance = 1.0;

  // 下降每步只短借，不跨调用持有。
  static final Matrix4 _scratch = Matrix4.identity();

  /// 全局坐标对应的文档位置；文档没有已挂载成员时为 null。
  SelectionPointHit? resolve(Offset global) {
    if (!root.attached || !root.hasSize || registry.isEmpty) return null;
    final transform = root.getTransformTo(null);
    if (transform.invert() == 0) return null;
    final local = MatrixUtils.transformPoint(transform, global);
    return _descend(local) ?? _nearest(local);
  }

  /// 右键点在段间留白时，保留横坐标并投影到下一段首行，不沿用拖选的上一段末尾。
  /// 整篇正文上方或下方的空白则投影到首行或末行。
  SelectionPointHit? resolveForContextMenu(Offset global) => _projectGap(resolve(global), global, nearest: false);

  /// 横坐标不变。块的下外边距归下一段，Flex 间距按距离分界；右键始终优先下一段。
  SelectionPointHit? _projectGap(SelectionPointHit? point, Offset global, {required bool nearest}) {
    if (point == null || point.vertical == 0 || point.participant.selectionIsAtomic) return point;
    var target = point.participant;
    var local = point.local;
    if (point.vertical > 0) {
      final index = registry.orderOf(registry.memberOf(target)!);
      final next = registry.entries.elementAtOrNull(registry._afterParagraph(index))?.participant;
      if (next != null && next.attached && next.hasSize) {
        final position = next.box.globalToLocal(global);
        final top = next.selectionLineGeometryAt(0)?.lineTop ?? next.selectionHitTestBounds?.top ?? 0;
        final last = target.selectionLineGeometryAt(target.selectionTextLength);
        final bottom = last == null ? target.size.height : last.lineTop + last.lineHeight;
        final box = target.box;
        final margin = box is RenderDiv && local.dy >= box.selfHitRect.bottom && local.dy < box.size.height;
        if (position.dy < top && (!nearest || margin || top - position.dy <= local.dy - bottom + _edgeTolerance)) {
          target = next;
          local = position;
        }
      }
    }
    final bounds = target.selectionHitTestBounds ?? (Offset.zero & target.size);
    if (bounds.isEmpty) return point;
    final inset = math.min(_edgeTolerance, bounds.height / 2);
    return _leaf(target, Offset(local.dx, local.dy.clamp(bounds.top + inset, bounds.bottom - inset)));
  }

  /// 空白点解析：从根出发，每层只看「子树内含成员」的直接子节点。
  ///
  /// - 有子盒包含指针 → 进入（重叠时取绘制顺序最上层）；
  /// - 否则按容器主轴：块轴 floor（间隙归上方子盒）、行内轴最近；
  /// - 层叠布局越出全部子盒时按最近分支下降。
  /// 到达成员后在其本地坐标落点：行带内 x 投影，上方 → 0，下方 → 末尾，
  /// 正反向拖到同一空白点解析出同一文档边界。
  SelectionPointHit? _descend(Offset rootPoint) {
    RenderObject node = root;
    var point = rootPoint;
    descend:
    for (var depth = 0; depth < 256; depth++) {
      if (!identical(node, root)) {
        final participant = registry.participantAt(node);
        if (participant != null) {
          // 父段落不是行内组件的叶子。只有落在真实子盒内才深入，行间和字间仍由父段定位。
          if (participant.selectionContent?.selectionPlaceholderOffsets != null) {
            for (final child in registry.markedChildren(node).reversed) {
              if (child is! RenderBox || !child.hasSize) continue;
              if (child.parentData case DivTextParentData(paintable: false)) continue;
              final local = _pointIntoChild(node, child, point);
              if (local == null || !child.size.contains(local)) continue;
              node = child;
              point = local;
              continue descend;
            }
          }
          return _leaf(participant, point);
        }
      }
      final children = registry.markedChildren(node);
      if (children.isEmpty) return null;
      final next = children.length == 1 ? children.first : _pick(node, children, point);
      if (next == null) return null;
      final into = _pointIntoChild(node, next, point);
      if (into == null) return null;
      point = into;
      node = next;
    }
    return null;
  }

  SelectionPointHit _leaf(SelectionParticipant participant, Offset local) {
    final length = participant.selectionTextLength;
    final bounds = participant.selectionHitTestBounds ?? (Offset.zero & participant.size);
    final vertical = local.dy < bounds.top
        ? -1
        : local.dy > bounds.bottom
        ? 1
        : 0;
    final offset = switch (vertical) {
      < 0 => 0,
      > 0 => length,
      _ => participant.selectionOffsetForLocalPosition(local).clamp(0, length),
    };
    return SelectionPointHit(
      participant,
      offset,
      local,
      inside: _contains(participant, bounds, local),
      vertical: vertical,
    );
  }

  bool _contains(SelectionParticipant participant, Rect bounds, Offset local) {
    if (!bounds.inflate(_edgeTolerance).contains(local)) return false;
    if (participant.selectionContainsLocalPosition(local)) return true;
    if (_isRtlVisualLineEndMiss(participant, local)) return true;
    return (local.dx - bounds.left).abs() <= _edgeTolerance || (local.dx - bounds.right).abs() <= _edgeTolerance;
  }

  bool _isRtlVisualLineEndMiss(SelectionParticipant participant, Offset local) {
    if (participant.selectionTextDirection != TextDirection.rtl) return false;
    final length = participant.selectionTextLength;
    final offset = participant.selectionOffsetForLocalPosition(local).clamp(0, length);
    if (offset != length) return false;
    final line = participant.selectionLineGeometryAt(offset);
    if (line == null || line.lineHeight <= 0) return false;
    return local.dy >= line.lineTop - _edgeTolerance &&
        local.dy <= line.lineTop + line.lineHeight + _edgeTolerance &&
        local.dx <= line.lineLeft + _rtlLineEndTolerance;
  }

  /// 平铺最近兜底：下降因几何异常拿不到结果时，行带包含者优先，其余比矩形边缘距离。
  SelectionPointHit? _nearest(Offset rootPoint) {
    SelectionParticipant? best;
    Matrix4? bestTransform;
    var bestInBand = false;
    var bestDistance = double.infinity;
    for (final participant in registry.ordered) {
      if (!participant.hasSize) continue;
      final transform = participant.getTransformTo(root);
      final bounds = MatrixUtils.transformRect(
        transform,
        participant.selectionHitTestBounds ?? (Offset.zero & participant.size),
      );
      debugVisitCount++;
      final inBand = rootPoint.dy >= bounds.top && rootPoint.dy <= bounds.bottom;
      if (bestInBand && !inBand) continue;
      final dx = _horizontalEdgeDistance(bounds, rootPoint.dx);
      final dy = rootPoint.dy - rootPoint.dy.clamp(bounds.top, bounds.bottom);
      final distance = dx * dx + dy * dy;
      if ((inBand && !bestInBand) || distance < bestDistance) {
        best = participant;
        bestTransform = transform;
        bestDistance = distance;
        bestInBand = inBand;
      }
      if (distance == 0) break;
    }
    if (best == null || bestTransform == null || bestTransform.invert() == 0) return null;
    return _leaf(best, MatrixUtils.transformPoint(bestTransform, rootPoint));
  }

  Offset? _pointIntoChild(RenderObject parent, RenderObject child, Offset point) {
    try {
      final transform = _scratch..setIdentity();
      parent.applyPaintTransform(child, transform);
      final inverse = Matrix4.tryInvert(transform);
      return inverse == null ? null : MatrixUtils.transformPoint(inverse, point);
    } catch (_) {
      return null;
    }
  }

  /// 子盒在父本地坐标中的矩形；每个子节点只做一次 applyPaintTransform。
  Rect? _rectInParent(RenderObject parent, RenderObject child) {
    debugVisitCount++;
    try {
      final local = child is RenderBox ? (child.hasSize ? Offset.zero & child.size : Rect.zero) : child.paintBounds;
      if (local.isEmpty) return null;
      if (!identical(child.parent, parent)) {
        // 层叠分支穿透包装层后取的是更深的内容盒。
        return MatrixUtils.transformRect(child.getTransformTo(parent), local);
      }
      final transform = _scratch..setIdentity();
      parent.applyPaintTransform(child, transform);
      return MatrixUtils.transformRect(transform, local);
    } catch (_) {
      return null;
    }
  }

  static double _horizontalEdgeDistance(Rect rect, double dx) {
    if (dx < rect.left) return rect.left - dx;
    if (dx > rect.right) return dx - rect.right;
    return 0.0;
  }

  /// 多个候选子节点时选择下降目标。
  ///
  /// 先取包含指针的（绘制顺序最上层），否则按容器主轴：块轴 floor（WebKit/Blink 块方向
  /// 取「最后一个 top ≤ y 的子盒」，全在下方时取首个），行内轴最近（比 dx，再比 dy，再取靠左）。
  /// 主轴优先读容器声明，未知容器由子盒堆叠形态推断。按主轴单调排布的 Flex 用二分，
  /// 长距离移动最多读取 O(log n) 个子盒，同段和相邻段移动通常只读取两三个子盒。
  RenderObject? _pick(RenderObject parent, List<RenderObject> children, Offset point) {
    // 标准 Flex 的布局偏移保证主轴单调且互不重叠。自定义的绘制变换或负间距需要逐个比较。
    if (parent is RenderFlex && parent.runtimeType == RenderFlex && parent.spacing >= 0 && children.length > 4) {
      final vertical = parent.direction == Axis.vertical;
      final monotonic = vertical
          ? parent.verticalDirection == VerticalDirection.down
          : parent.textDirection == TextDirection.ltr;
      if (monotonic) return _pickMonotonic(parent, children, point, vertical: vertical);
    }
    return _pickGeneral(parent, children, point, stack: parent is RenderStack || parent is SelectionPaintOrderChildren);
  }

  RenderObject? _pickMonotonic(RenderFlex parent, List<RenderObject> children, Offset point, {required bool vertical}) {
    final position = vertical ? point.dy : point.dx;
    var low = 0;
    var high = children.length - 1;
    final hint = _flexSearchHints[children];
    var middle = hint ?? ((low + high) >> 1);
    final adjacentProbes = hint == null ? 0 : 2;
    Rect? beforeBounds;
    Rect? afterBounds;
    for (var probe = 0; low <= high; probe++) {
      final rect = _rectInParent(parent, children[middle]);
      // 零尺寸子盒破坏单调性判断，交给逐个比较。
      if (rect == null) return _pickGeneral(parent, children, point, stack: false);
      // 块轴含下一块的顶边。行内轴保留 x 恰好等于右盒左边时的两个候选。
      final before = vertical ? rect.top <= position : rect.left < position;
      if (before) {
        beforeBounds = rect;
        low = middle + 1;
      } else {
        afterBounds = rect;
        high = middle - 1;
      }
      if (probe < adjacentProbes) {
        middle = before ? low : high;
      } else {
        middle = (low + high) >> 1;
      }
    }

    final before = high < 0 ? null : children[high] as RenderBox;
    final after = low == children.length ? null : children[low] as RenderBox;
    if (!_areCurrentFlexNeighbors(parent, before, after)) {
      // 内部重排可能由子树独立完成布局。二分找到的边界须在当前树上相邻，否则重建文档序。
      registry.invalidate();
      return _pickGeneral(parent, registry.markedChildren(parent), point, stack: false);
    }
    _flexSearchHints[children] = math.min(low, children.length - 1);

    if (beforeBounds == null) return after;
    if (vertical || afterBounds == null) return before;
    // 共边时 x 到两盒的距离均为 0，真正包含该点的盒优先。
    if (afterBounds.contains(point)) return after;
    final beforeDx = _horizontalEdgeDistance(beforeBounds, point.dx);
    final afterDx = _horizontalEdgeDistance(afterBounds, point.dx);
    if (beforeDx != afterDx) return beforeDx < afterDx ? before : after;
    double dy(Rect rect) => (point.dy - point.dy.clamp(rect.top, rect.bottom)).abs();
    return dy(afterBounds) < dy(beforeBounds) ? after : before;
  }

  bool _areCurrentFlexNeighbors(RenderFlex parent, RenderBox? before, RenderBox? after) {
    if (before != null && !identical(before.parent, parent)) return false;
    var sibling = before == null ? parent.firstChild : parent.childAfter(before);
    while (!identical(sibling, after)) {
      if (sibling == null || registry.isMarked(sibling)) return false;
      sibling = parent.childAfter(sibling);
    }
    return true;
  }

  RenderObject? _pickGeneral(RenderObject parent, List<RenderObject> children, Offset point, {required bool stack}) {
    RenderObject? containing;
    Rect? union;
    var maxWidth = 0.0;
    var maxHeight = 0.0;
    final rects = <(RenderObject, Rect)>[];
    for (final child in children) {
      final rect = _rectInParent(parent, stack ? _branchContent(child) : child);
      if (rect == null) continue;
      rects.add((child, rect));
      union = union == null ? rect : union.expandToInclude(rect);
      maxWidth = math.max(maxWidth, rect.width);
      maxHeight = math.max(maxHeight, rect.height);
      // 后者覆盖前者 = 绘制上层。
      if (rect.contains(point)) containing = child;
    }
    if (containing != null) return containing;
    if (rects.isEmpty || union == null) return null;

    if (stack && !union.contains(point)) {
      RenderObject? nearest;
      var nearestDistance = double.infinity;
      for (final (child, rect) in rects) {
        final dx = _horizontalEdgeDistance(rect, point.dx);
        final dy = point.dy - point.dy.clamp(rect.top, rect.bottom);
        final distance = dx * dx + dy * dy;
        // 同距时沿绘制序选上层，越出顶边后不能突然退回同起点的正文分支。
        if (distance <= nearestDistance) {
          nearest = child;
          nearestDistance = distance;
        }
      }
      return nearest;
    }

    final declared = _axisOf(parent);
    final bool vertical;
    if (declared != null) {
      vertical = declared == Axis.vertical;
    } else {
      final verticalRatio = maxHeight <= 0 ? 1.0 : union.height / maxHeight;
      final horizontalRatio = maxWidth <= 0 ? 1.0 : union.width / maxWidth;
      vertical = verticalRatio >= horizontalRatio;
    }

    if (vertical) {
      RenderObject? floor;
      Rect? floorRect;
      RenderObject? first;
      Rect? firstRect;
      for (final (child, rect) in rects) {
        if (firstRect == null || rect.top < firstRect.top) {
          first = child;
          firstRect = rect;
        }
        if (rect.top > point.dy) continue;
        final replace =
            floorRect == null ||
            rect.top > floorRect.top ||
            (rect.top == floorRect.top &&
                _horizontalEdgeDistance(rect, point.dx) < _horizontalEdgeDistance(floorRect, point.dx));
        if (replace) {
          floor = child;
          floorRect = rect;
        }
      }
      return floor ?? first;
    }

    RenderObject? nearest;
    Rect? nearestRect;
    var nearestDx = double.infinity;
    var nearestDy = double.infinity;
    for (final (child, rect) in rects) {
      final dx = _horizontalEdgeDistance(rect, point.dx);
      final dy = point.dy < rect.top
          ? rect.top - point.dy
          : point.dy > rect.bottom
          ? point.dy - rect.bottom
          : 0.0;
      final current = nearestRect;
      final better =
          dx < nearestDx ||
          (dx == nearestDx && (dy < nearestDy || (dy == nearestDy && current != null && rect.left < current.left)));
      if (better) {
        nearestDx = dx;
        nearestDy = dy;
        nearest = child;
        nearestRect = rect;
      }
    }
    return nearest;
  }

  /// 容器声明的下降主轴；null = 未知（回退几何推断）。
  static Axis? _axisOf(RenderObject parent) {
    if (parent is RenderFlex) return parent.direction;
    // Wrap 的 run 沿交叉轴堆叠：先找 run 再在 run 内找项。
    if (parent is RenderWrap) return parent.direction == Axis.horizontal ? Axis.vertical : Axis.horizontal;
    if (parent is ScrollViewport) return parent.axis;
    if (parent is RenderViewportBase) return axisDirectionToAxis(parent.axisDirection);
    return null;
  }

  /// 层叠分支穿透单子包装层，避免正文的全屏 padding 抢走导航空白处的端点。
  RenderObject _branchContent(RenderObject branch) {
    var node = branch;
    for (var depth = 0; depth < 256; depth++) {
      if (registry.participantAt(node) != null || node is ScrollViewport || node is RenderViewportBase) return node;
      final children = registry.markedChildren(node);
      if (children.length != 1) return node;
      node = children.single;
    }
    return node;
  }
}
