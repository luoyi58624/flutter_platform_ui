import 'package:flutter/foundation.dart' show ValueNotifier, internal, protected, visibleForTesting;
import 'package:flutter/rendering.dart' hide Border, BorderStyle;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart'
    show MouseCursor, PointerEnterEventListener, PointerExitEventListener, MouseTrackerAnnotation;

import '../../../foundation/benchmark_probe.dart';
import '../../../styles/style/dimension.dart';
import '../../../styles/style/resolved.dart';
import '../../../styles/style/style.dart';
import '../../selection/core/participant.dart'
    show OnSelectionPaint, reattachSelectionParticipantsInSubtree, selectionParticipantOf;
import '../semantics/frame.dart';
import '../semantics/render_semantics.dart';
import '../semantics/semantics.dart';
import '../style/engin/bit_mask.dart';
import '../style/engin/field_spec.dart';
import 'content.dart';
import 'box_painter.dart';
import 'hit_bounds.dart';
import 'scroll_cursor_freeze.dart';

part '_intrinsics.dart';
part 'box_insets.dart';
part 'frame.dart';
part 'hit_test.dart';
part 'layout_reference.dart';
part 'paint_controller.dart';
part 'test_access.dart';

class _DivParentData extends ContainerBoxParentData<RenderBox> {}

/// 只消费当前帧的盒模型。不会查找样式祖先、解析声明或驱动动画。
///
/// 独立使用时通过 [RenderDiv.resolved] 提供首帧，用 [applyStyle] 提交后续帧。
/// 百分比和自然尺寸由真实约束、子内容决定；渲染树父子关系不构成样式继承。
class RenderDiv extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        RenderBoxContainerDefaultsMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        _LayoutReferenceBox,
        OverflowHitBounds
    implements MouseTrackerAnnotation {
  /// 初值在插入渲染树之前即生效，不需要先提交一份默认样式。
  ///
  /// [child] 可以是字符串或不含 WidgetSpan 的自绘内容。手工子树使用 [add]、
  /// [remove] 操作一个 RenderBox；Widget 子树和行内 Widget 请交给 Div。
  RenderDiv.resolved(ResolvedStyle value, {this._semantics, Object? child}) {
    // RenderObject 在 super 构造期读取 isRepaintBoundary，彼时内容尚未就位。
    // 不能把尚未绘制的半透明正文记成已有图层的旧边界。首帧直接赋值，不走差异提交。
    _committedResolved = value;
    final box = value.box;
    if (box.opacity != null || box.filter != null || box.backdropFilter != null) {
      markNeedsCompositingBitsUpdate();
    }
    if (child != null || _semantics != null && !managesSlots) updateContent(child);
  }

  ResolvedStyle _committedResolved = .initial;
  bool _disposed = false;
  CustomClipper<Path>? _listenedClipper;
  ValueNotifier<int>? _geometryChanges;

  /// 下一次布局完成后回报盒尺寸。需要测量另一份约束时才附带目标快照。
  ({ResolvedStyle? target, void Function(Size current, Size target) complete})? _measurement;

  /// 由内容宿主管理插槽、内容与帧写入的盒子，不受手工单子树规则限制。
  @internal
  bool get managesSlots => false;

  /// 手工盒子只画快照给出的两种选区颜色；组件的逻辑继承由所属节点提供。
  @internal
  OnSelectionPaint get selectionPaint =>
      .new(bgColor: _committedResolved.selectionBackgroundColor, color: _committedResolved.selectionColor);

  /// 本帧的渲染输入。物理尺寸请在布局完成后读取 [boxSize]。
  ResolvedStyle get committedResolvedStyle {
    _checkAlive();
    return _committedResolved;
  }

  /// 独立盒子的唯一帧写入口。离树也可提交；等值输入不触发布局或重绘。
  void applyStyle(ResolvedStyle value) {
    _checkAlive();
    if (managesSlots) throw StateError('Div 的帧由 DivElement 提交。');
    if (_committedResolved == value) return;
    assert(BenchmarkProbe.trace(this, 'commit', FieldMask.empty));
    commitFrame(value, FieldSpecs.diff(_committedResolved, value));
  }

  void _checkAlive() {
    if (_disposed) throw StateError('RenderDiv 已销毁。');
  }

  @override
  bool debugValidateChild(RenderObject child) => child is RenderBox;

  /// paint 编排协作体（backgroundImage 生命周期 + backdrop layer + paint 编排）。
  _PaintController? _paintControllerOrNull;

  _PaintController get _paintController => _paintControllerOrNull ??= _PaintController(this);

  DivContent? _content;

  /// 自绘正文是否因溢出被裁切，不包括外部盒子的圆角、遮罩和子组件。
  /// 可在布局后判断是否需要显示完整内容提示。
  bool get isContentClipped => _content?.clipsHitBounds ?? false;

  /// 更新独立盒子的自绘内容。组件盒子的内容与插槽由 DivElement 统一更新。
  void updateContent(Object? payload) {
    _checkAlive();
    if (managesSlots) throw StateError('Div 的内容由 DivElement 提交。');
    DivContent.validateManual(payload, _semantics);
    if (payload != null && firstChild != null) throw StateError('请先用 remove 移除已有的 RenderBox。');
    commitContent(payload);
  }

  /// 内容区原点 = margin + padding 内缩，节点局部坐标（文本与单子摆位基准）。
  Offset get contentOrigin => _contentOrigin;

  RenderBox? get _singleWidgetChild => _content == null ? firstChild : null;

  /// margin 内侧真实视觉盒的起点。背景、边框、子内容命中都从这里开始。
  Offset get boxOrigin => _boxOrigin;

  /// margin 内侧真实视觉盒尺寸，不含 margin。
  Size get boxSize => _boxSize;

  /// dry 只查询几何；真实布局才写 child offset 和文本上下文。
  Size _layoutContent(
    BoxConstraints constraints,
    Offset contentOrigin, {
    ResolvedStyle? resolvedOverride,
    bool widthIsDefinite = false,
    bool dry = false,
  }) {
    final resolved = resolvedOverride ?? _committedResolved;
    final content = _content;
    if (content != null) {
      return content.layout(constraints, contentOrigin, style: resolved, fillWidth: widthIsDefinite, dry: dry);
    }
    final child = _singleWidgetChild;
    if (child == null) return Size.zero;
    final box = resolved.box;
    final alignment = box.alignment?.resolve(resolved.inheritedBox.direction ?? TextDirection.ltr);
    final childConstraints = alignment == null ? constraints : constraints.loosen();
    final Size childSize;
    if (dry) {
      childSize = child.getDryLayout(childConstraints);
    } else {
      child.layout(childConstraints, parentUsesSize: true);
      childSize = child.size;
    }
    var contentSize = childSize;
    if (alignment != null) {
      final widthFactor = box.width?.resolve(_availableWidthFor(constraints.maxWidth)) == null
          ? FieldSpecs.validFactor(box.widthFactor)
          : null;
      final heightFactor = box.height?.resolve(_availableHeightFor(constraints.maxHeight)) == null
          ? FieldSpecs.validFactor(box.heightFactor)
          : null;
      contentSize = Size(
        widthFactor == null && constraints.hasBoundedWidth ? constraints.maxWidth : childSize.width,
        heightFactor == null && constraints.hasBoundedHeight ? constraints.maxHeight : childSize.height,
      );
    }
    if (!dry) {
      final slack = Offset(contentSize.width - childSize.width, contentSize.height - childSize.height);
      (child.parentData! as BoxParentData).offset = contentOrigin + (alignment?.alongOffset(slack) ?? Offset.zero);
    }
    return alignment == null ? contentSize : constraints.constrain(contentSize);
  }

  /// 绘制按需内容模块或普通子项。
  void _paintContent(PaintingContext context, Offset offset) {
    final content = _content;
    if (content != null) {
      content.paint(context, offset);
    } else {
      defaultPaint(context, offset);
    }
  }

  bool _hitTestContent(BoxHitTestResult result, Offset position) {
    final content = _content;
    if (content != null) return content.hitTest(result, position);
    final child = firstChild;
    if (child == null) return false;
    // 零偏移不改变命中坐标或矩阵，普通单子节点无需逐层压入平移变换。
    if (child == lastChild && (child.parentData! as BoxParentData).offset == Offset.zero) {
      return child.hitTest(result, position: position);
    }
    return defaultHitTestChildren(result, position: position);
  }

  bool _includeFocusSemantics = false;
  bool _focusableForSemantics = false;
  bool _focusedForSemantics = false;
  Semantics? _semantics;

  int _debugLayoutCount = 0;

  /// layout 次数（测试用：锁定 paint-only 字段不触发 layout）。
  int get debugLayoutCount => _debugLayoutCount;

  /// 当前语义配置。
  Semantics? get semantics => _semantics;

  /// 语义配置推送，变更标 semantics 脏。
  set semantics(Semantics? value) {
    _checkAlive();
    if (!managesSlots) DivContent.validateManual(_content?.payload, value);
    if (_semantics == value) return;
    _semantics = value;
    markNeedsSemanticsUpdate();
  }

  /// 从全局坐标转换到当前帧的内容区，包含自身绘制变换和像素对齐偏移。
  Offset globalToContent(Offset point) {
    var local = globalToLocal(point);
    if (_pixelShift != Offset.zero) local -= _pixelShift;
    final transform = _boxTransform();
    if (transform != null) {
      final inverse = Matrix4.tryInvert(transform);
      if (inverse != null) local = MatrixUtils.transformPoint(inverse, local);
    }
    return local - _contentOrigin;
  }

  // --- Single child --------------------------------------------------------

  /// 插入由宿主管理的子树。[RenderDiv.resolved] 只能接收一个 RenderBox，不能和自绘内容并存。
  @override
  void insert(RenderBox child, {RenderBox? after}) {
    _checkAlive();
    if (!managesSlots && (_content != null || firstChild != null)) {
      throw StateError('RenderDiv.resolved 只能持有一份自绘载荷或一个 RenderBox 子树。');
    }
    super.insert(child, after: after);
  }

  @override
  void setupParentData(RenderObject child) {
    final content = _content;
    if (content != null) {
      content.setupParentData(child);
    } else if (child.parentData is! _DivParentData) {
      child.parentData = _DivParentData();
    }
  }

  // --- Layout --------------------------------------------------------------

  // ===========================================================================
  // Intrinsic sizes —— RenderBox API 接到内容区 computeIntrinsicSizes
  // ===========================================================================
  //
  // Flutter `RenderBox` 默认实现返回 0；不 override 的话 `IntrinsicWidth` /
  // `IntrinsicHeight` widget 拿不到正确尺寸。这里把 4 个 API 接到 FC：
  //
  @override
  double computeMinIntrinsicWidth(double height) => _measureIntrinsic(height, width: true, isMin: true);

  @override
  double computeMaxIntrinsicWidth(double height) => _measureIntrinsic(height, width: true, isMin: false);

  @override
  double computeMinIntrinsicHeight(double width) => _measureIntrinsic(width, width: false, isMin: true);

  @override
  double computeMaxIntrinsicHeight(double width) => _measureIntrinsic(width, width: false, isMin: false);

  _BoxLayout _prepareLayout(ResolvedStyle resolved, BoxConstraints constraints) => _BoxLayout.resolve(
    resolved,
    constraints,
    availableWidth: _availableWidthFor,
    availableHeight: _availableHeightFor,
    ignorePadding: _paddingConsumer != null,
  );

  // --- padding 移交 -----------------------------------------------------------

  RenderObject? _paddingConsumer;
  EdgeInsets? _consumedPadding;

  /// 把本节点的 padding 交给后代 [consumer] 施加，例如编辑器把它作为滚动视口内的内容内边距。
  ///
  /// 移交后本节点的布局与 intrinsic 不再按 padding 内缩，子内容铺满视觉盒；背景、边框与 margin 不变。
  /// [consumer] 通过 [resolvedPadding] 读取已解析的值（含主题、状态变体与过渡），padding 变化时
  /// 本节点在自己的布局中标记后代重新布局。同一时刻只能移交给一个后代，传 null 收回。
  @internal
  void delegatePadding(RenderObject? consumer) {
    if (identical(_paddingConsumer, consumer)) return;
    _paddingConsumer = consumer;
    _consumedPadding = null;
    markNeedsLayout();
  }

  /// [consumer] 不再施加本节点的 padding 时调用；已移交给其他后代时不受影响。
  @internal
  void releasePadding(RenderObject consumer) {
    if (identical(_paddingConsumer, consumer)) delegatePadding(null);
  }

  /// 已按方向解析的 padding；移交与否都返回样式声明的值。
  /// 组件实现层可据此计算调整尺寸时的内容边界。
  EdgeInsets get resolvedPadding => _BoxInsets.outerInsets(_committedResolved);

  // 移交的 padding 变了：子内容的约束不变，需要直接标记接收方及边缘槽位重排。
  void _syncConsumedPadding() {
    final consumer = _paddingConsumer;
    if (consumer == null) return;
    final padding = resolvedPadding;
    if (padding == _consumedPadding) return;
    _consumedPadding = padding;
    invokeLayoutCallback<BoxConstraints>((_) {
      // content 的槽位与 editor 共用留白；变化时同一轮重新测量，避免动作区落后一帧。
      void invalidate(RenderObject node) {
        node.markNeedsLayout();
        node.visitChildren(invalidate);
      }

      visitChildren(invalidate);
    });
  }

  void _applyLayoutReference(double? width, double? height, {bool notify = true}) {
    if (!_setLayoutReference(width, height) || !notify) return;
    // 叶子仍要记住参照，后续可能插入子树；没有消费者时不进入布局回调。
    if (firstChild != null || !managesSlots && runtimeType != RenderDiv) _markSubtreeNeedsLayoutForReference();
  }

  @override
  bool get _dependsOnAncestorReferenceWidth {
    if (!hasSize || constraints.hasBoundedWidth) return false;
    final box = _committedResolved.box;
    return _usesRelativeLength(box.width) || _usesRelativeLength(box.minWidth) || _usesRelativeLength(box.maxWidth);
  }

  @override
  bool get _dependsOnAncestorReferenceHeight {
    if (!hasSize || constraints.hasBoundedHeight) return false;
    final box = _committedResolved.box;
    return _usesRelativeLength(box.height) || _usesRelativeLength(box.minHeight) || _usesRelativeLength(box.maxHeight);
  }

  static bool _usesRelativeLength(Dimension? value) =>
      value?.kind == LengthKind.percent || value?.kind == LengthKind.calc;

  /// auto 终点必须测量真实子树；临时参照和富文本上下文在测量后恢复。
  Size _layoutBoxSizeForResolved(ResolvedStyle resolved, _BoxLayout committed) {
    final metrics = _prepareLayout(resolved, constraints);
    _applyLayoutReference(metrics.referenceWidth, metrics.referenceHeight);
    try {
      final content = _layoutContent(
        metrics.inner,
        metrics.contentOrigin,
        resolvedOverride: resolved,
        widthIsDefinite: metrics.used.hasTightWidth,
      );
      return metrics.resolveSize(content);
    } finally {
      _applyLayoutReference(committed.referenceWidth, committed.referenceHeight);
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final metrics = _prepareLayout(_committedResolved, constraints);
    final content = _layoutContent(
      metrics.inner,
      metrics.contentOrigin,
      widthIsDefinite: metrics.used.hasTightWidth,
      dry: true,
    );
    return constraints.constrain(metrics.addMargin(metrics.resolveSize(content)));
  }

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final metrics = _prepareLayout(_committedResolved, constraints);
    final content = _layoutContent(
      metrics.inner,
      metrics.contentOrigin,
      widthIsDefinite: metrics.used.hasTightWidth,
      dry: true,
    );
    final box = metrics.resolveSize(content);
    final contentSize = Size(
      (box.width - metrics.padding.horizontal).clamp(0.0, double.infinity),
      (box.height - metrics.padding.vertical).clamp(0.0, double.infinity),
    );
    final current = _content;
    if (current != null) {
      return current.dryBaseline(
        metrics.inner,
        contentSize,
        metrics.contentOrigin,
        baseline,
        fillWidth: metrics.used.hasTightWidth,
      );
    }
    final child = _singleWidgetChild;
    if (child == null) return null;
    final alignment = _committedResolved.box.alignment?.resolve(
      _committedResolved.inheritedBox.direction ?? TextDirection.ltr,
    );
    final childConstraints = alignment == null ? metrics.inner : metrics.inner.loosen();
    final childBaseline = child.getDryBaseline(childConstraints, baseline);
    if (childBaseline == null) return null;
    final childSize = child.getDryLayout(childConstraints);
    final offset = alignment?.alongOffset(
      Offset(contentSize.width - childSize.width, contentSize.height - childSize.height),
    );
    return metrics.contentOrigin.dy + (offset?.dy ?? 0) + childBaseline;
  }

  /// 空盒只约束像素尺寸；没有盒距和尺寸声明的自绘内容直接使用父约束。
  /// 两者都无需派生子约束或查找百分比参照。dry layout 仍走完整路径，便于对照。
  bool _layoutSimpleLeaf() {
    final box = _committedResolved.box;
    final w = box.width, h = box.height;
    final content = _content;
    if (box.margin != null ||
        box.padding != null ||
        box.widthFactor != null ||
        box.heightFactor != null ||
        box.aspectRatio != null ||
        box.minWidth != null ||
        box.maxWidth != null ||
        box.minHeight != null ||
        box.maxHeight != null ||
        (content != null && (w != null || h != null)) ||
        (w != null && (w.kind != .pixels || !w.pxPart.isFinite)) ||
        (h != null && (h.kind != .pixels || !h.pxPart.isFinite))) {
      return false;
    }

    final limits = constraints;
    final oldOrigin = _boxOrigin;
    _boxOrigin = _contentOrigin = .zero;
    final next = content == null
        ? limits.constrainDimensions(w?.pxPart ?? 0, h?.pxPart ?? 0)
        : limits.constrain(content.layout(limits, .zero, style: _committedResolved, fillWidth: limits.hasTightWidth));
    if (_pixelSnap != null && (oldOrigin != .zero || _boxSize != next)) _pixelSnap = null;
    _boxSize = next;
    // 以后可能插入依赖祖先尺寸的子树。宽松约束下的隐式零值不是百分比参照。
    _setLayoutReference(
      w != null || limits.hasTightWidth ? next.width : null,
      h != null || limits.hasTightHeight ? next.height : null,
    );
    size = next;
    content?.finishLayout(next);
    return true;
  }

  @override
  void performLayout() {
    assert(++_debugLayoutCount > 0);
    assert(++BenchmarkProbe.performLayoutCount > 0);
    markHitBoundsDirty();
    if (firstChild == null &&
        _paddingConsumer == null &&
        _measurement == null &&
        (managesSlots || runtimeType == RenderDiv) &&
        _layoutSimpleLeaf()) {
      return;
    }
    _syncConsumedPadding();
    final metrics = _prepareLayout(_committedResolved, constraints);
    final measurement = _measurement;
    Size? natural;
    if (measurement != null) {
      _measurement = null;
      final target = measurement.target;
      if (target != null) natural = _layoutBoxSizeForResolved(target, metrics);
    }
    final oldOrigin = _boxOrigin;
    _boxOrigin = metrics.margin.topLeft;
    _contentOrigin = metrics.contentOrigin;
    _applyLayoutReference(metrics.referenceWidth, metrics.referenceHeight, notify: hasSize);
    final content = _layoutContent(metrics.inner, _contentOrigin, widthIsDefinite: metrics.used.hasTightWidth);
    final boxSize = metrics.resolveSize(content);
    // 祖先可能跳过绘制。新的布局不能沿用旧盒子的命中和语义尺寸。
    if (_pixelSnap != null && (oldOrigin != _boxOrigin || _boxSize != boxSize)) _pixelSnap = null;
    _boxSize = boxSize;
    final contentWidth = (_boxSize.width - metrics.padding.horizontal).clamp(0.0, double.infinity);
    final contentHeight = (_boxSize.height - metrics.padding.vertical).clamp(0.0, double.infinity);
    // min/max 和 factor 会改变最终内容区，必须按最终尺寸重新对齐。
    final alignment = _committedResolved.box.alignment;
    final child = _singleWidgetChild;
    if (alignment != null && child != null && child.hasSize) {
      final slack = Offset(contentWidth - child.size.width, contentHeight - child.size.height);
      (child.parentData! as BoxParentData).offset =
          _contentOrigin +
          alignment.resolve(_committedResolved.inheritedBox.direction ?? TextDirection.ltr).alongOffset(slack);
    }
    size = constraints.constrain(metrics.addMargin(_boxSize));
    _content?.finishLayout(Size(contentWidth, contentHeight));
    if (measurement != null && !_disposed && attached) measurement.complete(boxSize, natural ?? boxSize);
    final frame = firstChild;
    if (frame is RenderDivSemanticsFrame) {
      final data = frame.parentData! as BoxParentData;
      frame.updateGeometry(_paintBoxSize, data.offset - _boxOrigin);
      data.offset = _boxOrigin;
    }
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final content = _content;
    if (content != null) return content.actualBaseline(baseline);
    final c = _singleWidgetChild;
    if (c == null || !c.hasSize) return null;
    final childBaseline = c.getDistanceToActualBaseline(baseline);
    if (childBaseline == null) return null;
    final pd = c.parentData;
    final childOffset = pd is BoxParentData ? pd.offset.dy : _contentOrigin.dy;
    return childOffset + childBaseline;
  }

  /// 无界 boxMaxW 时爬 [_LayoutReferenceBox] 链取参照供百分比 resolve；有界
  /// 直接透传。返回 ∞ → resolve 折回 null → 上游按 auto 兜底，行为不变。
  ///
  /// 爬链只在该轴无界时发生（有界短路），单次 O(树深)、一帧至多两回
  /// （resolve + resolveNodeSize），不做缓存。
  double _availableWidthFor(double boxMaxW) =>
      boxMaxW.isFinite ? boxMaxW : (_LayoutReferenceBox.ancestorReferenceWidth(this) ?? double.infinity);

  double _availableHeightFor(double boxMaxH) =>
      boxMaxH.isFinite ? boxMaxH : (_LayoutReferenceBox.ancestorReferenceHeight(this) ?? double.infinity);

  /// 布局时判断外框高度是否由父约束、显式高度或宽高比确定，而非由内容撑开。
  /// 自定义内容可据此决定是否填满外框给予的宽松高度。
  bool hasDefiniteHeight(BoxConstraints outer) {
    final box = committedResolvedStyle.box;
    return outer.hasTightHeight ||
        box.height?.resolve(_availableHeightFor(outer.maxHeight)) != null ||
        (box.aspectRatio != null && box.width?.resolve(_availableWidthFor(outer.maxWidth)) != null);
  }

  /// 视觉盒相对包含 margin 的节点原点。
  Offset _boxOrigin = Offset.zero;

  /// 真实视觉盒尺寸，不含 margin。
  Size _boxSize = Size.zero;

  Rect get _boxRect => _boxOrigin & _paintBoxSize;

  /// 内容区在节点 (0,0) 坐标系中的起点 = margin + padding（border 仅绘制不占位）。
  /// paint / hit-test 都要相对它偏移子内容。
  Offset _contentOrigin = Offset.zero;

  // --- Paint ---------------------------------------------------------------

  /// 当前节点是否需要合成层。
  ///
  /// `backdropFilter` 必须进入 `BackdropFilterLayer`（默认裁剪也要以 clip
  /// layer 包住该合成层）、`filter` 必须进入 `ImageFilterLayer`；这里把合成
  /// 需求暴露给 Flutter pipeline，避免祖先裁剪或本节点裁剪在 layer / canvas
  /// 路径之间出现不一致。
  @override
  bool get alwaysNeedsCompositing =>
      (_content?.needsCompositing ?? false) ||
      _usesCompositedOpacity ||
      _committedResolved.box.backdropFilter != null ||
      _committedResolved.box.filter != null;

  /// 除可直接混入前景色的内容外，半透明盒使用标准 OpacityLayer 整体合成。
  bool get _usesCompositedOpacity =>
      _committedResolved.box.opacity != null && _resolveOpacity(_committedResolved).layer < 255;

  /// 内容与宿主层只允许一方应用半透明。全透明及滤镜路径由绘制控制器处理。
  ({int content, int layer}) _resolveOpacity(ResolvedStyle style) {
    final box = style.box;
    const none = (content: 255, layer: 255);
    if (box.opacity == null || box.filter != null || box.backdropFilter != null) return none;
    final alpha = DivBoxPainter.opacityAlpha(box.opacity);
    if (alpha == 0 || alpha == 255) return none;
    // 单独的 OpacityLayer 按字形估算边界分配离屏区域，可能截掉实际光栅化后的边缘。
    // 只在没有其他绘制操作时交给内容处理，背景与文字等叠加仍须整体合成。
    if (_content?.canPaintOpacity(style) == true &&
        _PaintController.classifyPaintOps(box) == _PaintController._opOpacity) {
      return (content: alpha, layer: 255);
    }
    return (content: 255, layer: alpha);
  }

  void _syncCompositedOpacity(ResolvedStyle oldResolved, ResolvedStyle newResolved) {
    final oldAlpha = _resolveOpacity(oldResolved).layer;
    final newAlpha = _resolveOpacity(newResolved).layer;
    if (oldAlpha == newAlpha) return;
    if (oldAlpha == 255 || newAlpha == 255) {
      markNeedsCompositingBitsUpdate();
    } else {
      markNeedsCompositedLayerUpdate();
    }
  }

  @override
  bool get isRepaintBoundary => _usesCompositedOpacity;

  @override
  OffsetLayer updateCompositedLayer({required covariant OpacityLayer? oldLayer}) {
    final layer = oldLayer ?? OpacityLayer();
    // 复杂树里半透明 → 不透明的合成位回收可能比 paint 晚一拍；旧层必须
    // 原实例复用到框架摘除，过渡帧置 255 可避免重复透明且保持视觉等价。
    layer.alpha = _resolveOpacity(_committedResolved).layer;
    return layer;
  }

  /// 只有空盒或一个矩形底色，不需要持有图片、图层或路径资源。
  ResolvedBox? _directPaintFor;

  /// 首次绘制和复杂形态退回简单形态都从这里画底色，再画内容。
  void _paintDirect(PaintingContext context, Offset offset, Color? background) {
    if (background != null) {
      final origin = _boxOrigin == Offset.zero ? offset : offset + _boxOrigin;
      context.canvas.drawRect(
        _decorationRect(origin),
        _PaintController._fill(background, _committedResolved.options?.isAntiAlias != false),
      );
    }
    _paintContent(context, offset);
  }

  // 命中、裁剪和语义共用绘制边界。布局和变换中心仍使用原始尺寸。
  ({Offset shift, Size size})? _pixelSnap;
  Offset get _pixelShift => _pixelSnap?.shift ?? Offset.zero;
  Size get _paintBoxSize => _pixelSnap?.size ?? _boxSize;

  /// 只计算本次绘制的直角装饰矩形；不写入 _pixelSnap，保持事件、子内容和语义坐标不变。
  Rect _decorationRect(Offset origin) {
    final options = _committedResolved.options;
    if (options?.snapDecoration == true && options?.pixelSnap != true) {
      final snap = _snapToPixel();
      if (snap != null) return (origin + snap.shift) & snap.size;
    }
    return origin & _paintBoxSize;
  }

  // 同一条边由相邻两盒分别计算时，浮点误差可能使半像素向两侧取整。保留负数向外舍入的规则。
  static double _roundPixel(double value) => (value + (value < 0 ? -1e-10 : 1e-10)).roundToDouble();

  ({Offset shift, Size size})? _snapToPixel() {
    final root = owner?.rootNode;
    if (root == null) return null;
    // 显式寻址到根视图，矩阵包含设备像素比和祖先的缩放、平移。
    final parentTransform = getTransformTo(root);
    final m = parentTransform.storage;
    bool axisAligned() => m[1] == 0 && m[4] == 0 && m[3] == 0 && m[7] == 0 && m[15] == 1 && m[0] > 0 && m[5] > 0;
    if (!axisAligned()) return null;
    final scaleX = m[0], scaleY = m[5];
    final local = _boxTransform();
    if (local != null) {
      parentTransform.multiply(local);
      if (!axisAligned()) return null;
    }
    // 四边分别取整，让相邻盒子共用同一条物理边界。
    final x = m[12] + m[0] * _boxOrigin.dx;
    final y = m[13] + m[5] * _boxOrigin.dy;
    final right = x + m[0] * _boxSize.width;
    final bottom = y + m[5] * _boxSize.height;
    if (!x.isFinite || !y.isFinite || !right.isFinite || !bottom.isFinite) return null;
    final left = _roundPixel(x), top = _roundPixel(y);
    // 偏移在自身变换之外，只除祖先缩放。尺寸在变换内，需除以总缩放。
    final dx = (left - x) / scaleX, dy = (top - y) / scaleY;
    final width = (_roundPixel(right) - left) / m[0], height = (_roundPixel(bottom) - top) / m[5];
    if (dx == 0 && dy == 0 && width == _boxSize.width && height == _boxSize.height) return null;
    final last = _pixelSnap;
    if (last != null &&
        last.shift.dx == dx &&
        last.shift.dy == dy &&
        last.size.width == width &&
        last.size.height == height) {
      return last;
    }
    return (shift: Offset(dx, dy), size: Size(width, height));
  }

  void _setPixelSnap(({Offset shift, Size size})? snap) {
    if (_pixelSnap == snap) return;
    _pixelSnap = snap;
    final frame = firstChild;
    if (frame is RenderDivSemanticsFrame) frame.updateGeometry(_paintBoxSize);
    markHitBoundsDirty();
    markNeedsSemanticsUpdate();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_committedResolved.options?.pixelSnap == true) {
      _setPixelSnap(_snapToPixel());
      final shift = _pixelShift;
      if (shift != Offset.zero) offset += shift;
    }
    final pc = _paintControllerOrNull;
    if (pc != null) {
      pc.paint(context, offset);
      return;
    }
    final box = committedResolvedStyle.box;
    if (!identical(box, _directPaintFor)) {
      final bits = _PaintController.classifyPaintOps(box);
      if (bits != 0 && bits != _PaintController._opBg) {
        _directPaintFor = null;
        _paintController.paint(context, offset, initialOps: bits);
        return;
      }
      _directPaintFor = box;
    }
    _paintDirect(context, offset, box.bgColor);
  }

  /// 当前节点自身的 paint transform。
  ///
  /// paint / hit-test / applyPaintTransform 必须共用同一套矩阵，避免视觉位置、
  /// 事件坐标和 global/local 坐标链出现分裂。
  Matrix4? _boxTransform() =>
      DivBoxPainter.resolveEffectiveTransform(offset: _boxOrigin, size: _boxSize, resolved: _committedResolved);

  Matrix4? _effectivePaintTransform() {
    final box = _boxTransform();
    if (_pixelShift == Offset.zero) return box;
    final translation = Matrix4.translationValues(_pixelShift.dx, _pixelShift.dy, 0);
    if (box != null) translation.multiply(box);
    return translation;
  }

  // --- Hit test ------------------------------------------------------------

  // --- 溢出命中边界协议（OverflowHitBounds，plan: hit-test-overflow-bounds） --

  @override
  Rect get selfHitRect => _boxRect;

  @override
  bool get clipsHitBounds {
    if (isContentClipped) return true;
    final box = _committedResolved.box;
    if (box.clipPath != null) return true;
    final clip = box.clipBehavior;
    return clip != null && clip != Clip.none;
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    final box = _committedResolved.box;
    final clipper = box.clipPath;
    final outer = _boxRect;
    if (clipper != null) return clipper.getApproximateClipRect(_paintBoxSize).shift(_boxOrigin);
    final clip = box.clipBehavior;
    if (clip == null || clip == Clip.none) return null;
    final radius = DivBoxPainter.effectiveBorderRadius(
      box,
      textDirection: _committedResolved.inheritedBox.direction ?? TextDirection.ltr,
    );
    return DivBoxPainter.resolveContentRRect(outer, radius).outerRect;
  }

  @override
  Matrix4? get hitBoundsTransform => _effectivePaintTransform();

  @override
  void visitHitBoundsChildren(void Function(RenderBox child, Offset offset) visitor) {
    final content = _content;
    if (content != null) {
      content.visitHitBoundsChildren(visitor);
      return;
    }
    visitChildren((child) {
      if (child is RenderBox) visitor(child, (child.parentData! as BoxParentData).offset);
    });
  }

  // --- 命中：只处理物理几何和调用方给出的命中策略。------------------------------

  /// 有独立交互需要时由子类指定。不指定则按背景和子内容命中。
  @protected
  HitTestBehavior? get hitBehavior => null;

  /// 记录已经过变换与裁剪的落点。
  @protected
  void recordHit(BoxHitTestResult result, Offset position) => result.add(BoxHitTestEntry(this, position));

  /// 悬停引起位移时保留原入口区域，避免静止指针在相邻帧反复进出。
  @protected
  Rect? get hoverEntryBounds => null;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    _content?.beginHitTest();
    final opacity = (_committedResolved.box.opacity as num?)?.toDouble();
    if (opacity != null && opacity <= 0) return false;

    // 仅像素平移时直接记录偏移，避免构造和反转矩阵。
    if (_committedResolved.box.transform == null) {
      final shift = _pixelShift;
      if (shift == Offset.zero) return _hitTestLocal(result, position);
      return result.addWithPaintOffset(offset: shift, position: position, hitTest: _hitTestLocal);
    }
    return result.addWithPaintTransform(
      transform: _effectivePaintTransform(),
      position: position,
      hitTest: _hitTestLocal,
    );
  }

  @override
  bool hitTestSelf(Offset position) {
    if (!_containsForHitTest(position)) return false;
    // pointer-events: none —— 自身（背景 / 事件 / 焦点点击入口）对指针透明。
    if (_pointerEventsNone) return false;
    final behavior = hitBehavior;
    if (behavior != null) return behavior == .opaque;
    return _committedResolved.box.bgColor != null;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return _hitTestContent(result, position);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final shift = _pixelShift;
    if (shift != Offset.zero) transform.translateByDouble(shift.dx, shift.dy, 0.0, 1.0);
    if (_committedResolved.box.transform != null) {
      final box = _boxTransform();
      if (box != null) transform.multiply(box);
    }
    final content = _content;
    if (content != null) {
      content.applyPaintTransform(child, transform);
    } else {
      final offset = (child.parentData! as BoxParentData).offset;
      if (offset != Offset.zero) transform.translateByDouble(offset.dx, offset.dy, 0.0, 1.0);
    }
  }

  @override
  PointerEnterEventListener? get onEnter => null;

  @override
  PointerExitEventListener? get onExit => null;

  @override
  MouseCursor get cursor => resolveCursor(_committedResolved.inheritedBox.cursor);

  /// 前景、内容和滚动时冻结的光标遵循同一优先级。
  @protected
  MouseCursor resolveCursor(MouseCursor? value) {
    final next = value ?? _content?.cursor ?? MouseCursor.defer;
    return !identical(next, MouseCursor.defer) && ScrollCursorFreeze.contains(this) ? MouseCursor.defer : next;
  }

  @override
  bool get validForMouseTracker =>
      attached &&
      (onEnter != null ||
          onExit != null ||
          _committedResolved.inheritedBox.cursor != null && !ScrollCursorFreeze.contains(this));

  /// 容器捕获可见盒；外边距用于排布，不能扩大该区域的语义窗口。
  @override
  Rect get semanticBounds {
    final bounds = _semantics?.container == true && hasSize ? _boxRect : super.semanticBounds;
    return _pixelShift == Offset.zero ? bounds : bounds.shift(_pixelShift);
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (firstChild is RenderDivSemanticsFrame) {
      // 阻断必须位于内容语义边界之外，更新才能使先绘制的兄弟重新参与计算。
      if (!DivSemanticsConfiguration.excludesChildren(_semantics)) {
        config.isBlockingSemanticsOfPreviouslyPaintedNodes = _semantics?.blockPreviousSemantics ?? false;
      }
      return;
    }
    describeContainerSemantics(config);
  }

  /// 内部容器坐标宿主复用本视图的语义、动作与焦点配置。
  @internal
  void describeContainerSemantics(SemanticsConfiguration config) {
    if (!DivSemanticsConfiguration.excludesChildren(_semantics)) _content?.describeSemantics(config);
    DivSemanticsConfiguration.apply(
      config,
      semantics: _semantics,
      textDirection: _committedResolved.inheritedBox.direction,
      includeFocusSemantics: _includeFocusSemantics,
      focusableForSemantics: _focusableForSemantics,
      focusedForSemantics: _focusedForSemantics,
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (DivSemanticsConfiguration.excludesChildren(_semantics)) return;
    super.visitChildrenForSemantics(visitor);
  }

  @override
  void markNeedsSemanticsUpdate() {
    super.markNeedsSemanticsUpdate();
    final frame = firstChild;
    if (frame is RenderDivSemanticsFrame) frame.markNeedsSemanticsUpdate();
  }

  @override
  SemanticsNode? get debugSemantics {
    final frame = firstChild;
    return frame is RenderDivSemanticsFrame ? frame.debugSemantics : super.debugSemantics;
  }

  /// 保留实例方法的解绑语义，离树后裁剪器不能继续持有该盒子。
  void _handleClipperReclip() {
    markNeedsPaint();
    _publishGeometry();
  }

  // --- Lifecycle -----------------------------------------------------------

  @override
  void attach(PipelineOwner owner) {
    _checkAlive();
    super.attach(owner);
    _listenToClipper(_committedResolved.box.clipPath);
    _content?.attach();
  }

  @override
  void detach() {
    super.detach();
    _content?.detach();
    _measurement = null;
    _listenToClipper(null);
    _paintControllerOrNull?.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
    _measurement = null;
    _geometryChanges?.dispose();
    _geometryChanges = null;
    _listenToClipper(null);
    _content?.dispose();
    _content = null;
    _paintControllerOrNull?.dispose();
    _paintControllerOrNull = null;
    _directPaintFor = null;
    _semantics = null;
    _committedResolved = .initial;
    super.dispose();
  }
}
