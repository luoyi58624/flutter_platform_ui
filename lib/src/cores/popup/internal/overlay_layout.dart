part of '../index.dart';

/// 根据目标矩形和面板尺寸定位浮层，在安全区域内额外预留边距。
class _OverlayLayout extends AbstractLayoutBuilder<ElPopupGeometry?> {
  /// 指针定位可传入零尺寸的 [target]，其余规则与元素定位一致。
  const _OverlayLayout({
    super.key,
    required this.direction,
    required this.alignment,
    this.pointer = false,
    this.centered = false,
    this.overlapTarget = false,
    this.viewportPadding = const EdgeInsets.all(8),
    required this.panelOffset,
    required this.target,
    required this.viewport,
    this.matchMinWidth = false,
    this.crossOffset = 0,
    this.positionBuilder,
    this.followTarget = false,
    required this.onResolved,
    required this.builder,
  });

  /// 测量和最终呈现在同一次布局中构建，几何不会延迟到下一帧。
  @override
  final Widget Function(BuildContext, ElPopupGeometry?) builder;

  /// 首选展开方向。
  final AxisDirection direction;

  /// 沿目标边缘的对齐方式。
  final Alignment alignment;

  /// 指针面板从零尺寸目标出发，水平和垂直两轴分别留出间距、独立翻转。
  final bool pointer;

  /// 居中覆盖时跳过外侧翻转，仍然使用同一套视口约束与滚动跟随。
  final bool centered;

  /// 主轴改从目标的另一条边展开，不改变实际锚点或交叉轴对齐。
  final bool overlapTarget;

  final EdgeInsets viewportPadding;

  /// 元素与指针共用。边距大于可用空间时在安全范围内折叠到零尺寸。
  static Rect paddedViewport(Rect safeArea, EdgeInsets padding) {
    assert(padding.isNonNegative && padding.horizontal.isFinite && padding.vertical.isFinite);
    if (padding == EdgeInsets.zero) return safeArea;
    final rect = padding.deflateRect(safeArea);
    if (rect.width >= 0 && rect.height >= 0) return rect;
    return Rect.fromCenter(
      center: Offset(
        rect.center.dx.clamp(safeArea.left, safeArea.right),
        rect.center.dy.clamp(safeArea.top, safeArea.bottom),
      ),
      width: math.max(0, rect.width),
      height: math.max(0, rect.height),
    );
  }

  /// 沿实际展开方向计算的面板偏移，保留原始目标矩形。
  final Offset panelOffset;

  /// 相对 Overlay 的目标矩形。
  final Rect target;

  /// 相对 Overlay 的可用范围。
  final Rect viewport;

  /// 在视口内让面板至少与目标等宽。
  final bool matchMinWidth;

  /// 沿首选方位的交叉轴偏移位置。
  final double crossOffset;

  /// 面板测量后提供位置，结果仍受可用视口约束。
  final Offset Function(Rect target, Size panel)? positionBuilder;

  /// 元素滚出 Overlay 时保持相对落点，不隐藏，也不钉在可视区边缘。
  final bool followTarget;

  /// 布局完成时报告实际方向、矩形和箭头落点。
  final ValueChanged<ElPopupGeometry> onResolved;

  @override
  RenderAbstractLayoutBuilderMixin<ElPopupGeometry?, RenderBox> createRenderObject(BuildContext context) =>
      _RenderOverlayLayout(this);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    (renderObject as _RenderOverlayLayout).configuration = this;
  }
}

class _RenderOverlayLayout extends RenderShiftedBox
    with RenderObjectWithLayoutCallbackMixin, RenderAbstractLayoutBuilderMixin<ElPopupGeometry?, RenderBox> {
  _RenderOverlayLayout(this._configuration) : super(null);

  _OverlayLayout _configuration;
  ElPopupGeometry? _anchorReference;
  ElPopupGeometry? _layoutGeometry;
  AxisDirection? _lastSide;

  @override
  ElPopupGeometry? get layoutInfo => _layoutGeometry;

  set configuration(_OverlayLayout value) {
    final old = _configuration;
    _configuration = value;
    final placementChanged =
        old.pointer != value.pointer ||
        old.direction != value.direction ||
        old.centered != value.centered ||
        old.overlapTarget != value.overlapTarget ||
        old.viewportPadding != value.viewportPadding ||
        old.alignment != value.alignment ||
        old.panelOffset != value.panelOffset ||
        old.crossOffset != value.crossOffset ||
        old.positionBuilder != value.positionBuilder ||
        old.followTarget != value.followTarget;
    if (placementChanged) _anchorReference = null;
    if (placementChanged ||
        old.target != value.target ||
        old.matchMinWidth != value.matchMinWidth ||
        old.viewport != value.viewport) {
      _lastSide = null;
      markNeedsLayout();
    }
  }

  Rect get _target => _configuration.target;

  // 空间判断和最终定位必须从同一条边算起，避免明明能覆盖放下却提前翻转。
  double _edge(AxisDirection side) {
    final overlap = _configuration.overlapTarget;
    final offset = _configuration.panelOffset;
    return switch (side) {
      AxisDirection.up => (overlap ? _target.bottom : _target.top) - offset.dy,
      AxisDirection.down => (overlap ? _target.top : _target.bottom) + offset.dy,
      AxisDirection.left => (overlap ? _target.right : _target.left) - offset.dx,
      AxisDirection.right => (overlap ? _target.left : _target.right) + offset.dx,
    };
  }

  double _space(AxisDirection side, Rect viewport) => switch (side) {
    AxisDirection.up => _edge(side) - viewport.top,
    AxisDirection.down => viewport.bottom - _edge(side),
    AxisDirection.left => _edge(side) - viewport.left,
    AxisDirection.right => viewport.right - _edge(side),
  };

  bool _vertical(AxisDirection side) => axisDirectionToAxis(side) == Axis.vertical;

  AxisDirection _chooseSide(Size panel, Rect viewport) {
    if (_configuration.pointer) {
      return _space(.down, viewport) >= panel.height ? .down : .up;
    }
    // 仅内容尺寸变化时优先沿用实际展开边，避免过滤后变短又跳回首选侧。
    final preferred = _lastSide ?? _configuration.direction;
    final opposite = flipAxisDirection(preferred);
    final vertical = _vertical(preferred);
    final extent = vertical ? panel.height : panel.width;
    final preferredSpace = _space(preferred, viewport);
    final oppositeSpace = _space(opposite, viewport);
    if (preferredSpace >= extent) return preferred;
    if (oppositeSpace >= extent) return opposite;
    // 主轴不变：左右只互换，上下只互换；两侧均不足时保留尺寸后平移。
    return preferredSpace >= oppositeSpace ? preferred : opposite;
  }

  // 镜像时连同实际对齐档一起返回，不能仅根据面板坐标反推（例如目标与面板等高）。
  (double, double) _crossPosition(
    double anchorStart,
    double anchorExtent,
    double panelExtent,
    double alignment,
    double viewportStart,
    double viewportEnd,
  ) {
    if (_configuration.pointer) {
      final right = _edge(AxisDirection.right);
      return right + panelExtent <= viewportEnd ? (right, -1.0) : (_edge(AxisDirection.left) - panelExtent, 1.0);
    }
    final offset = _configuration.panelOffset;
    anchorStart += _vertical(_configuration.direction) ? offset.dx : offset.dy;
    final available = anchorExtent - panelExtent;
    final preferred = anchorStart + available * (1 + alignment) / 2;
    if (preferred >= viewportStart && preferred + panelExtent <= viewportEnd) return (preferred, alignment);
    final mirrored = anchorStart + available * (1 - alignment) / 2;
    if (mirrored >= viewportStart && mirrored + panelExtent <= viewportEnd) return (mirrored, -alignment);
    return (preferred, alignment);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    // 构建调度归测量宿主所有：内容自行刷新也会重新测量，不被最终的紧约束截断。
    runLayoutCallback();
    final panel = child;
    if (panel == null) return;
    final viewport = _OverlayLayout.paddedViewport(_configuration.viewport, _configuration.viewportPadding);
    final target = _target;
    final panelOffset = _configuration.panelOffset;
    final alignment = _configuration.alignment;
    // 只按整个可用视口限制尺寸。单侧不足时允许覆盖目标，不能再次挤压面板。
    final anchorWidth = math.min(target.width, viewport.width);
    final loose = BoxConstraints(
      minWidth: _configuration.matchMinWidth ? anchorWidth : 0,
      maxWidth: viewport.width,
      maxHeight: viewport.height,
    );
    // 测量结果尚未呈现；第二阶段会在同帧给内容最终方向和已分配的尺寸。
    panel.layout(loose, parentUsesSize: true);
    Offset? customPosition;
    if (_configuration.positionBuilder case final positionBuilder?) {
      // 调用方可能按后代的真实尺寸和变换定位，必须在允许读取后代布局的回调阶段执行。
      invokeLayoutCallback<BoxConstraints>(
        (_) => customPosition = positionBuilder(target.shift(panelOffset), panel.size),
      );
    }
    final rootBounds = Offset.zero & size;
    final anchorVisible = target.isEmpty ? rootBounds.contains(target.center) : rootBounds.overlaps(target);
    final follow = _configuration.followTarget && !anchorVisible && _anchorReference != null && customPosition == null;
    final directional = customPosition == null && !_configuration.centered;
    final side = !directional
        ? _configuration.direction
        : follow
        ? _anchorReference!.direction!
        : _chooseSide(panel.size, viewport);
    final vertical = _vertical(side);
    final childSize = panel.size;
    final (cross, crossAlign) = vertical
        ? _crossPosition(target.left, target.width, childSize.width, alignment.x, viewport.left, viewport.right)
        : _crossPosition(target.top, target.height, childSize.height, alignment.y, viewport.top, viewport.bottom);
    final centered = _configuration.centered ? target.center + panelOffset - childSize.center(Offset.zero) : null;
    final position =
        customPosition ??
        centered ??
        switch (side) {
          AxisDirection.up => Offset(cross, _edge(side) - childSize.height),
          AxisDirection.down => Offset(cross, _edge(side)),
          AxisDirection.left => Offset(_edge(side) - childSize.width, cross),
          AxisDirection.right => Offset(_edge(side), cross),
        };
    final crossOffset = _vertical(_configuration.direction)
        ? Offset(_configuration.crossOffset, 0)
        : Offset(0, _configuration.crossOffset);
    final shifted = position + crossOffset;
    final offset = follow
        ? _anchorReference!.panelRect.topLeft + target.topLeft - _anchorReference!.anchorRect.topLeft
        : _configuration.followTarget && !anchorVisible && customPosition == null
        ? shifted
        : Offset(
            shifted.dx.clamp(viewport.left, math.max(viewport.left, viewport.right - childSize.width)),
            shifted.dy.clamp(viewport.top, math.max(viewport.top, viewport.bottom - childSize.height)),
          );
    // 动画沿实际展开侧取目标的对齐点；气泡箭头仍指向目标中心。
    final targetOrigin = !directional || _configuration.overlapTarget
        ? Alignment.center
        : follow
        ? _anchorReference!.targetOrigin
        : switch (side) {
            AxisDirection.up => Alignment(crossAlign, -1),
            AxisDirection.down => Alignment(crossAlign, 1),
            AxisDirection.left => Alignment(-1, crossAlign),
            AxisDirection.right => Alignment(1, crossAlign),
          };
    final geometry = ElPopupGeometry(
      direction: directional ? side : null,
      anchorRect: target,
      panelRect: offset & childSize,
      targetOrigin: targetOrigin,
    );
    if (!follow) _anchorReference = geometry;
    _lastSide = geometry.direction;
    _layoutGeometry = geometry;
    _configuration.onResolved(geometry);
    // 最终几何只决定本次呈现，不反向改写测量尺寸，消除构建与定位的反馈循环。
    runLayoutCallback();
    child!.layout(BoxConstraints.tight(childSize), parentUsesSize: true);
    (child!.parentData! as BoxParentData).offset = offset;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_configuration.followTarget) {
      context.pushClipRect(needsCompositing, offset, _configuration.viewport, super.paint);
    } else {
      super.paint(context, offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (!_configuration.followTarget || _configuration.viewport.contains(position)) &&
      super.hitTestChildren(result, position: position);

  @override
  Rect? describeApproximatePaintClip(covariant RenderObject child) =>
      _configuration.followTarget ? _configuration.viewport : null;
}
