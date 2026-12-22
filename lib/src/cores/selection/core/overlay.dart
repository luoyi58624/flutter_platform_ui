part of 'core.dart';

Offset _identityGlobalToLocal(Offset global) => global;

/// 选区 handles 与 magnifier 的树内 chrome。
class SelectionOverlayChrome extends StatefulWidget {
  /// 创建。
  const SelectionOverlayChrome({
    super.key,
    required this.endpointsListenable,
    required this.dragInfoListenable,
    required this.scrollActivityListenable,
    required this.lineGeometryProvider,
    this.globalToLocal = _identityGlobalToLocal,
    required this.behavior,
    this.editable = false,
    this.active = true,
    this.transition,
    required this.handleColor,
    required this.showHandles,
    required this.showMagnifier,
    required this.showToolbar,
    required this.toolbarActions,
    this.toolbarActionsListenable,
    this.toolbarVisibleListenable,
    this.onToolbarAction,
    this.onHandleTap,
    this.onHandleExtentsChanged,
    required this.onHandleDragBegin,
    required this.onHandleDragUpdate,
    required this.onHandleDragEnd,
    this.onHandleDragCancel,
  });

  /// 端点几何通道。
  final ValueListenable<SelectionEndpointsInfo?> endpointsListenable;

  /// 拖动状态通道。
  final ValueListenable<SelectionDragInfo?> dragInfoListenable;

  /// 滚动状态通道。
  final ValueListenable<bool> scrollActivityListenable;

  /// 被拖端点的行几何 provider。
  final SelectionMagnifierLineGeometryProvider lineGeometryProvider;

  /// 全局坐标到 chrome 本地坐标的换算器。
  final Offset Function(Offset global) globalToLocal;

  /// 生效的平台 behavior。
  final ElSelectionBehavior behavior;
  final bool editable;

  /// 对外提供的独立外观构建配置。

  /// 退场时保留控件一段时间，但立即释放其交互热区。
  final bool active;
  final ElTransition? transition;

  /// handle 颜色。
  final Color handleColor;

  /// 是否显示 handles。
  final bool showHandles;

  /// 是否显示 magnifier。
  final bool showMagnifier;

  /// 是否显示移动端浮动工具条。
  final bool showToolbar;

  /// 工具条动作集（复制 / 全选，由 [ElDocsSelection] 转发 controller 能力）。
  final SelectionActions toolbarActions;

  /// 实时工具条动作通道；非 null 时优先于 [toolbarActions]。
  final ValueListenable<SelectionActions>? toolbarActionsListenable;

  /// 工具条显隐独立于句柄，光标水滴点击可切换工具条。
  final ValueListenable<bool>? toolbarVisibleListenable;

  /// 统一动作结束策略，内容命令本身不管理附属层。
  final ValueChanged<ContextMenuButtonType>? onToolbarAction;

  /// 折叠光标水滴的点击动作。
  final VoidCallback? onHandleTap;

  /// 回报两端实际拖动热区向文字锚点下方伸出的距离。
  final ValueChanged<({double start, double end})>? onHandleExtentsChanged;

  /// handle 开始拖动。
  final void Function(SelectionHandleSide side, Offset globalPosition, {int? pointer, PointerDeviceKind? kind})
  onHandleDragBegin;

  /// handle 拖动位置变化。
  final ValueChanged<Offset> onHandleDragUpdate;

  /// handle 正常拖动结束。
  final VoidCallback onHandleDragEnd;

  /// handle 系统取消，与正常抬起分开处理。
  final VoidCallback? onHandleDragCancel;

  @override
  State<SelectionOverlayChrome> createState() => _SelectionOverlayChromeState();
}

class _SelectionOverlayChromeState extends State<SelectionOverlayChrome> {
  final ValueNotifier<Rect?> _magnifierRectSink = ValueNotifier<Rect?>(null);
  ({double start, double end})? _handleExtents;

  void _publishHandleExtents(ElSelectionHandle? start, ElSelectionHandle? end) {
    double extent(ElSelectionHandle? handle) =>
        handle == null ? 0 : math.max(0, math.max(handle.size.height, handle.hitRect.bottom) - handle.anchor.dy);
    final next = (start: extent(start), end: extent(end));
    if (_handleExtents == next) return;
    _handleExtents = next;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _handleExtents == next) widget.onHandleExtentsChanged?.call(next);
    });
  }

  @override
  void dispose() {
    _magnifierRectSink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.endpointsListenable,
      builder: (context, _) {
        final endpoints = widget.endpointsListenable.value;
        final behavior = widget.behavior;
        ElSelectionHandle? buildHandle(SelectionHandleEndpoint? endpoint) {
          if (!widget.showHandles || endpoint == null) return null;
          final isStart = endpoint.side == SelectionHandleSide.start;
          final pointsLeft = endpoint.textDirection == TextDirection.rtl ? !isStart : isStart;
          return behavior.buildHandle(
            context,
            endpoints?.isCollapsed == true
                ? TextSelectionHandleType.collapsed
                : (pointsLeft ? TextSelectionHandleType.left : TextSelectionHandleType.right),
            endpoint.lineHeight,
            endpoint.handleColor ?? widget.handleColor,
          );
        }

        // 同一份构建结果同时提供句柄与工具条避让尺寸，避免重复调用外观构建器。
        final startHandle = buildHandle(endpoints?.start);
        final endHandle = endpoints?.isCollapsed == true ? null : buildHandle(endpoints?.end);
        _publishHandleExtents(startHandle, endHandle);
        double protrusion(ElSelectionHandle? handle, SelectionHandleEndpoint? endpoint) =>
            handle == null || endpoint?.visible != true ? 0 : math.max(0, handle.size.height - handle.anchor.dy);
        final handleHeight = math.max(protrusion(startHandle, endpoints?.start), protrusion(endHandle, endpoints?.end));
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            if (widget.showHandles && endpoints != null)
              _buildHandles(
                _HandlesLayer(
                  endpoints: endpoints,
                  startHandle: startHandle,
                  endHandle: endHandle,
                  endpointsListenable: widget.endpointsListenable,
                  dragInfoListenable: widget.dragInfoListenable,
                  scrollActivityListenable: widget.scrollActivityListenable,
                  magnifierRectListenable: _magnifierRectSink,
                  globalToLocal: widget.globalToLocal,
                  behavior: widget.behavior,
                  editable: widget.editable,
                  onHandleDragBegin: widget.onHandleDragBegin,
                  onHandleDragUpdate: widget.onHandleDragUpdate,
                  onHandleDragEnd: widget.onHandleDragEnd,
                  onHandleDragCancel: widget.onHandleDragCancel,
                  onHandleTap: widget.onHandleTap,
                ),
              ),
            if (widget.showMagnifier)
              SelectionMagnifierView(
                endpointsListenable: widget.endpointsListenable,
                dragInfoListenable: widget.dragInfoListenable,
                lineGeometryProvider: widget.lineGeometryProvider,
                globalToLocal: widget.globalToLocal,
                magnifierRectSink: _magnifierRectSink,
                behavior: widget.behavior,
                active: widget.active,
                transition: widget.transition,
              ),
            if (widget.showToolbar)
              _ToolbarLayer(
                behavior: behavior,
                endpointsListenable: widget.endpointsListenable,
                dragInfoListenable: widget.dragInfoListenable,
                scrollActivityListenable: widget.scrollActivityListenable,
                globalToLocal: widget.globalToLocal,
                transition: widget.transition,
                handleHeight: handleHeight,
                actions: widget.toolbarActions,
                actionsListenable: widget.toolbarActionsListenable,
                toolbarVisibleListenable: widget.toolbarVisibleListenable,
                onAction: widget.onToolbarAction,
              ),
          ],
        );
      },
    );
  }

  Widget _buildHandles(Widget child) {
    final transition = widget.transition;
    if (transition == null || transition.totalDuration == Duration.zero) {
      return widget.active ? child : const SizedBox.shrink();
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: widget.active ? 1 : 0),
      duration: transition.totalDuration,
      curve: transition.delayedCurve,
      child: child,
      builder: (context, opacity, child) => IgnorePointer(
        ignoring: !widget.active || opacity <= 0,
        child: Opacity(opacity: opacity.clamp(0.0, 1.0), child: child),
      ),
    );
  }
}

/// 移动端浮动工具条层：选区存在且无进行中拖动 / 滚动时，把
/// 共用工具条放在选区上方，空间不足时避让句柄放到下方。
class _ToolbarLayer extends StatefulWidget {
  const _ToolbarLayer({
    required this.endpointsListenable,
    required this.dragInfoListenable,
    required this.scrollActivityListenable,
    required this.globalToLocal,
    required this.behavior,
    required this.transition,
    required this.handleHeight,
    required this.actions,
    required this.actionsListenable,
    required this.toolbarVisibleListenable,
    required this.onAction,
  });

  final ValueListenable<SelectionEndpointsInfo?> endpointsListenable;
  final ValueListenable<SelectionDragInfo?> dragInfoListenable;
  final ValueListenable<bool> scrollActivityListenable;
  final Offset Function(Offset global) globalToLocal;
  final SelectionActions actions;
  final ElSelectionBehavior behavior;
  final ElTransition? transition;
  final double handleHeight;
  final ValueListenable<SelectionActions>? actionsListenable;
  final ValueListenable<bool>? toolbarVisibleListenable;
  final ValueChanged<ContextMenuButtonType>? onAction;

  @override
  State<_ToolbarLayer> createState() => _ToolbarLayerState();
}

class _ToolbarLayerState extends State<_ToolbarLayer> {
  bool _setStateDeferred = false;
  AxisDirection _edge = AxisDirection.up;

  @override
  void initState() {
    super.initState();
    _listen(widget);
  }

  @override
  void didUpdateWidget(covariant _ToolbarLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _unlisten(oldWidget);
    _listen(widget);
  }

  @override
  void dispose() {
    _unlisten(widget);
    super.dispose();
  }

  void _listen(_ToolbarLayer source) {
    source.dragInfoListenable.addListener(_handleChanged);
    source.scrollActivityListenable.addListener(_handleChanged);
    source.actionsListenable?.addListener(_handleChanged);
    source.toolbarVisibleListenable?.addListener(_handleChanged);
  }

  void _unlisten(_ToolbarLayer source) {
    source.dragInfoListenable.removeListener(_handleChanged);
    source.scrollActivityListenable.removeListener(_handleChanged);
    source.actionsListenable?.removeListener(_handleChanged);
    source.toolbarVisibleListenable?.removeListener(_handleChanged);
  }

  void _handleChanged() {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks ||
        phase == SchedulerPhase.transientCallbacks) {
      if (_setStateDeferred) return;
      _setStateDeferred = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _setStateDeferred = false;
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    Widget hidden() =>
        selection_toolbar.SelectionToolbar.hidden(behavior: widget.behavior, transition: widget.transition);
    final endpoints = widget.endpointsListenable.value;
    if (endpoints == null) {
      _edge = AxisDirection.up;
      return hidden();
    }
    final start = endpoints.start;
    final end = endpoints.end;
    if (start.visible != end.visible) _edge = start.visible ? AxisDirection.up : AxisDirection.down;
    // 滚动时仍记录最后可见的端点，工具条在滚动停稳后恢复。
    if (widget.toolbarVisibleListenable?.value == false ||
        widget.dragInfoListenable.value != null ||
        widget.scrollActivityListenable.value) {
      return hidden();
    }
    final actions = widget.actionsListenable?.value ?? widget.actions;
    final items = selectionActionItems(context, actions, onAction: widget.onAction);
    // 不存在外观时连选中文本提取和定位计算也跳过，避免长文档为隐藏工具条准备内容。
    if (widget.behavior.buildToolbar(context, items, isAbove: true) == null) {
      return const SizedBox.shrink();
    }
    final midX = (start.globalPosition.dx + end.globalPosition.dx) / 2;
    final anchor = endpoints.toolbarAnchor;
    var topGlobal = anchor?.topCenter ?? Offset(midX, math.min(start.globalPosition.dy, end.globalPosition.dy));
    var bottomGlobal = anchor?.bottomCenter ?? Offset(midX, math.max(start.globalBottom.dy, end.globalBottom.dy));
    final media = MediaQuery.maybeOf(context);
    final view = View.maybeOf(context);
    var globalViewport = media == null
        ? Offset.zero &
              (view == null
                  ? Size.zero
                  : Size(
                      view.physicalSize.width / view.devicePixelRatio,
                      view.physicalSize.height / view.devicePixelRatio,
                    ))
        : ElPopupGeometry.viewport(media.size, media);
    if (endpoints.dockViewport case final viewport?) {
      final visible = globalViewport.intersect(viewport);
      if (visible.isEmpty) return hidden();
      final edge =
          endpoints.toolbarEdge ??
          (bottomGlobal.dy <= visible.top
              ? AxisDirection.up
              : topGlobal.dy >= visible.bottom
              ? AxisDirection.down
              : _edge);
      globalViewport = visible;
      final anchor = selection_toolbar.selectionToolbarEdgeAnchor(visible, edge);
      topGlobal = bottomGlobal = anchor.center;
    }
    final projection = SelectionChromeProjectionScope.maybeOf(context);
    final projectedViewport = projection?.hostRectFromGlobal(globalViewport);
    // 宿主会在布局就绪后重建，不能把暂不可用的 host 坐标伪装成全局坐标。
    if (projection != null && projectedViewport == null) return const SizedBox.shrink();
    final viewportCorners = <Offset>[
      widget.globalToLocal(globalViewport.topLeft),
      widget.globalToLocal(globalViewport.topRight),
      widget.globalToLocal(globalViewport.bottomLeft),
      widget.globalToLocal(globalViewport.bottomRight),
    ];
    final localViewport =
        projectedViewport ??
        Rect.fromLTRB(
          viewportCorners.map((point) => point.dx).reduce(math.min),
          viewportCorners.map((point) => point.dy).reduce(math.min),
          viewportCorners.map((point) => point.dx).reduce(math.max),
          viewportCorners.map((point) => point.dy).reduce(math.max),
        );
    final text = actions.selectedText?.call();
    final dismiss = actions.dismiss;
    return selection_toolbar.SelectionToolbar(
      behavior: widget.behavior,
      transition: widget.transition,
      items: items,
      content: text == null || dismiss == null ? null : (text: text, dismiss: dismiss, replace: actions.replace),
      positionBuilder: (context, child, onSideChanged) => _ToolbarPositioner(
        localViewport: localViewport,
        projection: projection,
        topAnchor: widget.globalToLocal(topGlobal),
        bottomAnchor: widget.globalToLocal(bottomGlobal),
        handleHeight: widget.handleHeight,
        onSideChanged: onSideChanged,
        child: ElView(
          key: selectionToolbarKey,
          style: ElStyle(pointerEvents: .auto),
          child: child,
        ),
      ),
    );
  }
}

/// 工具条定位壳：撑满 chrome 层，按测得的子尺寸把工具条水平居中到锚点、
/// 上方形态锚点为工具条底边、下方形态为顶边，并钳制在 chrome 边界内。
class _ToolbarPositioner extends SingleChildRenderObjectWidget {
  const _ToolbarPositioner({
    required this.localViewport,
    required this.projection,
    required this.topAnchor,
    required this.bottomAnchor,
    required this.handleHeight,
    required this.onSideChanged,
    required super.child,
  });

  /// 当前 Flutter View 安全区换算到 chrome 本地后的矩形。
  final Rect localViewport;
  final SelectionChromeProjection? projection;
  final Offset topAnchor;
  final Offset bottomAnchor;
  final double handleHeight;
  final ValueChanged<bool> onSideChanged;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderToolbarPositioner(localViewport, projection, topAnchor, bottomAnchor, handleHeight, onSideChanged);

  @override
  void updateRenderObject(BuildContext context, covariant _RenderToolbarPositioner renderObject) {
    renderObject
      ..localViewport = localViewport
      ..projection = projection
      ..topAnchor = topAnchor
      ..bottomAnchor = bottomAnchor
      ..handleHeight = handleHeight
      ..onSideChanged = onSideChanged;
  }
}

class _RenderToolbarPositioner extends RenderShiftedBox {
  _RenderToolbarPositioner(
    this._localViewport,
    this._projection,
    this._topAnchor,
    this._bottomAnchor,
    this._handleHeight,
    this.onSideChanged,
  ) : super(null);

  ValueChanged<bool> onSideChanged;

  Rect _localViewport;

  set localViewport(Rect value) {
    if (_localViewport == value) return;
    _localViewport = value;
    markNeedsLayout();
  }

  SelectionChromeProjection? _projection;

  set projection(SelectionChromeProjection? value) {
    if (identical(_projection, value)) return;
    _projection = value;
    layer = null;
    markNeedsPaint();
  }

  Offset _topAnchor;

  set topAnchor(Offset value) {
    if (_topAnchor == value) return;
    _topAnchor = value;
    markNeedsLayout();
  }

  Offset _bottomAnchor;

  set bottomAnchor(Offset value) {
    if (_bottomAnchor == value) return;
    _bottomAnchor = value;
    markNeedsLayout();
  }

  double _handleHeight;

  set handleHeight(double value) {
    if (_handleHeight == value) return;
    _handleHeight = value;
    markNeedsLayout();
  }

  @override
  bool get alwaysNeedsCompositing => _projection != null || super.alwaysNeedsCompositing;

  @override
  void detach() {
    layer = null;
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    final loose = constraints.loosen();
    final projection = _projection;
    child.layout(
      BoxConstraints(
        maxWidth: math.min(
          loose.maxWidth,
          math.max(_localViewport.width - selection_toolbar.selectionToolbarGap * 2, 0.0),
        ),
        maxHeight: math.min(
          loose.maxHeight,
          math.max(_localViewport.height - selection_toolbar.selectionToolbarGap * 2, 0.0),
        ),
      ),
      parentUsesSize: true,
    );
    final childSize = child.size;
    if (projection != null) {
      (child.parentData! as BoxParentData).offset = _topAnchor;
      return;
    }
    var viewport = _localViewport.intersect(Offset.zero & size);
    if (viewport.isEmpty) viewport = Offset.zero & size;
    final placement = selection_toolbar.selectionToolbarPlacement(
      anchor: Rect.fromPoints(_topAnchor, _bottomAnchor),
      viewport: viewport,
      childSize: childSize,
      handleHeight: _handleHeight,
    );
    onSideChanged(placement.isAbove);
    (child.parentData! as BoxParentData).offset = placement.offset;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final projection = _projection;
    final child = this.child;
    if (projection == null || child == null) {
      super.paint(context, offset);
      return;
    }
    var unitLayer = layer;
    if (unitLayer is! SelectionChromeToolbarUnitLayer) {
      unitLayer = SelectionChromeToolbarUnitLayer(
        transformLink: projection.transformLink,
        paintAnchor: _topAnchor,
        topAnchor: _topAnchor,
        bottomAnchor: _bottomAnchor,
        childSize: child.size,
        viewport: _localViewport,
        handleHeight: _handleHeight,
        onSideChanged: onSideChanged,
      );
      layer = unitLayer;
    } else {
      unitLayer
        ..transformLink = projection.transformLink
        ..paintAnchor = _topAnchor
        ..topAnchor = _topAnchor
        ..bottomAnchor = _bottomAnchor
        ..childSize = child.size
        ..viewport = _localViewport
        ..handleHeight = _handleHeight
        ..onSideChanged = onSideChanged;
    }
    context.pushLayer(
      unitLayer,
      (paintingContext, layerOffset) => paintingContext.paintChild(child, layerOffset + _topAnchor),
      offset,
      childPaintBounds: const Rect.fromLTRB(
        double.negativeInfinity,
        double.negativeInfinity,
        double.infinity,
        double.infinity,
      ),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final projection = _projection;
    final child = this.child;
    final unitLayer = layer;
    if (projection == null || child == null || unitLayer is! SelectionChromeToolbarUnitLayer) {
      return super.hitTestChildren(result, position: position);
    }
    if (!unitLayer.lastVisible) return false;
    return result.addWithPaintTransform(
      transform: unitLayer.getLastTransform(),
      position: position,
      hitTest: (result, transformed) => result.addWithPaintOffset(
        offset: _topAnchor,
        position: transformed,
        hitTest: (result, transformed) => child.hitTest(result, position: transformed),
      ),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final unitLayer = layer;
    if (_projection == null || unitLayer is! SelectionChromeToolbarUnitLayer) {
      super.applyPaintTransform(child, transform);
      return;
    }
    final unitTransform = unitLayer.getLastTransform();
    if (unitTransform != null) transform.multiply(unitTransform);
    transform.translateByDouble(_topAnchor.dx, _topAnchor.dy, 0.0, 1.0);
  }

  @override
  bool hitTestSelf(Offset position) => false;
}

class _HandlesLayer extends StatelessWidget {
  const _HandlesLayer({
    required this.endpoints,
    required this.startHandle,
    required this.endHandle,
    required this.endpointsListenable,
    required this.dragInfoListenable,
    required this.scrollActivityListenable,
    required this.magnifierRectListenable,
    required this.globalToLocal,
    required this.behavior,
    this.editable = false,
    required this.onHandleDragBegin,
    required this.onHandleDragUpdate,
    required this.onHandleDragEnd,
    this.onHandleDragCancel,
    this.onHandleTap,
  });

  final SelectionEndpointsInfo endpoints;
  final ElSelectionHandle? startHandle;
  final ElSelectionHandle? endHandle;
  final ValueListenable<SelectionEndpointsInfo?> endpointsListenable;
  final ValueListenable<SelectionDragInfo?> dragInfoListenable;
  final ValueListenable<bool> scrollActivityListenable;
  final ValueListenable<Rect?> magnifierRectListenable;
  final Offset Function(Offset global) globalToLocal;
  final ElSelectionBehavior behavior;
  final bool editable;
  final void Function(SelectionHandleSide side, Offset globalPosition, {int? pointer, PointerDeviceKind? kind})
  onHandleDragBegin;
  final ValueChanged<Offset> onHandleDragUpdate;
  final VoidCallback onHandleDragEnd;
  final VoidCallback? onHandleDragCancel;
  final VoidCallback? onHandleTap;

  @override
  Widget build(BuildContext context) {
    // 显隐由定位 RenderObject 控制，卸载句柄会发送 PointerCancel 并中断在途拖拽。
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [_buildHandle(context, endpoints.start, startHandle), _buildHandle(context, endpoints.end, endHandle)],
    );
  }

  Widget _buildHandle(BuildContext context, SelectionHandleEndpoint endpoint, ElSelectionHandle? handle) {
    if (handle == null) return const SizedBox.shrink();
    final visualRect = (endpoint.globalBottom - handle.anchor) & handle.size;
    final hitRect = handle.hitRect.shift(visualRect.topLeft);
    return _HandlePositioner(
      key: ValueKey((endpoint.side == SelectionHandleSide.start) != endpoints.handlesSwapped),
      endpointsListenable: endpointsListenable,
      dragInfoListenable: dragInfoListenable,
      scrollActivityListenable: scrollActivityListenable,
      magnifierRectListenable: magnifierRectListenable,
      side: endpoint.side,
      hitTopLeftFromBottom: hitRect.topLeft - endpoint.globalBottom,
      visualTopLeftFromBottom: visualRect.topLeft - endpoint.globalBottom,
      hitSize: hitRect.size,
      visualSize: handle.size,
      hideDraggedHandle: behavior.resolveHideDraggedHandle(context, editable: editable),
      hideHandlesWhileScrolling: behavior.resolveHideHandlesWhileScrolling(context),
      hideHandleBehindMagnifier: behavior.resolveHideHandleBehindMagnifier(context),
      globalToLocal: globalToLocal,
      projection: SelectionChromeProjectionScope.maybeOf(context),
      child: selection_handle.SelectionHandle(
        handle: handle,
        acceptsPointer: behavior.acceptsHandlePointer,
        // 共用句柄直接送入拖动更新，不再为同一指针注册第二条全局路由。
        onDragStart: (position) => onHandleDragBegin(endpoint.side, position),
        onDragUpdate: onHandleDragUpdate,
        onDragEnd: onHandleDragEnd,
        onDragCancel: onHandleDragCancel,
        onPressed: endpoints.isCollapsed ? onHandleTap : null,
      ),
    );
  }
}

class _HandlePositioner extends SingleChildRenderObjectWidget {
  const _HandlePositioner({
    super.key,
    required this.endpointsListenable,
    required this.dragInfoListenable,
    required this.scrollActivityListenable,
    required this.magnifierRectListenable,
    required this.side,
    required this.hitTopLeftFromBottom,
    required this.visualTopLeftFromBottom,
    required this.hitSize,
    required this.visualSize,
    required this.hideDraggedHandle,
    required this.hideHandlesWhileScrolling,
    required this.hideHandleBehindMagnifier,
    required this.globalToLocal,
    required this.projection,
    required super.child,
  });

  final ValueListenable<SelectionEndpointsInfo?> endpointsListenable;
  final ValueListenable<SelectionDragInfo?> dragInfoListenable;
  final ValueListenable<bool> scrollActivityListenable;
  final ValueListenable<Rect?> magnifierRectListenable;
  final SelectionHandleSide side;
  final Offset hitTopLeftFromBottom;
  final Offset visualTopLeftFromBottom;
  final Size hitSize;
  final Size visualSize;
  final bool hideDraggedHandle;
  final bool hideHandlesWhileScrolling;
  final bool hideHandleBehindMagnifier;
  final Offset Function(Offset global) globalToLocal;
  final SelectionChromeProjection? projection;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderHandlePositioner(
      endpointsListenable: endpointsListenable,
      dragInfoListenable: dragInfoListenable,
      scrollActivityListenable: scrollActivityListenable,
      magnifierRectListenable: magnifierRectListenable,
      side: side,
      hitTopLeftFromBottom: hitTopLeftFromBottom,
      visualTopLeftFromBottom: visualTopLeftFromBottom,
      hitSize: hitSize,
      visualSize: visualSize,
      hideDraggedHandle: hideDraggedHandle,
      hideHandlesWhileScrolling: hideHandlesWhileScrolling,
      hideHandleBehindMagnifier: hideHandleBehindMagnifier,
      globalToLocal: globalToLocal,
      projection: projection,
    );
  }

  @override
  void updateRenderObject(BuildContext context, covariant _RenderHandlePositioner renderObject) {
    renderObject
      ..endpointsListenable = endpointsListenable
      ..dragInfoListenable = dragInfoListenable
      ..scrollActivityListenable = scrollActivityListenable
      ..magnifierRectListenable = magnifierRectListenable
      ..side = side
      ..hitTopLeftFromBottom = hitTopLeftFromBottom
      ..visualTopLeftFromBottom = visualTopLeftFromBottom
      ..hitSize = hitSize
      ..visualSize = visualSize
      ..hideDraggedHandle = hideDraggedHandle
      ..hideHandlesWhileScrolling = hideHandlesWhileScrolling
      ..hideHandleBehindMagnifier = hideHandleBehindMagnifier
      ..chromeGlobalToLocal = globalToLocal
      ..projection = projection;
  }
}

class _RenderHandlePositioner extends RenderShiftedBox {
  _RenderHandlePositioner({
    required ValueListenable<SelectionEndpointsInfo?> endpointsListenable,
    required ValueListenable<SelectionDragInfo?> dragInfoListenable,
    required ValueListenable<bool> scrollActivityListenable,
    required ValueListenable<Rect?> magnifierRectListenable,
    required SelectionHandleSide side,
    required Offset hitTopLeftFromBottom,
    required Offset visualTopLeftFromBottom,
    required Size hitSize,
    required Size visualSize,
    required bool hideDraggedHandle,
    required bool hideHandlesWhileScrolling,
    required bool hideHandleBehindMagnifier,
    required Offset Function(Offset global) globalToLocal,
    required SelectionChromeProjection? projection,
  }) : this._(
         endpointsListenable: endpointsListenable,
         dragInfoListenable: dragInfoListenable,
         scrollActivityListenable: scrollActivityListenable,
         magnifierRectListenable: magnifierRectListenable,
         side: side,
         hitTopLeftFromBottom: hitTopLeftFromBottom,
         visualTopLeftFromBottom: visualTopLeftFromBottom,
         hitSize: hitSize,
         visualSize: visualSize,
         hideDraggedHandle: hideDraggedHandle,
         hideHandlesWhileScrolling: hideHandlesWhileScrolling,
         hideHandleBehindMagnifier: hideHandleBehindMagnifier,
         globalToLocal: globalToLocal,
         projection: projection,
       );

  _RenderHandlePositioner._({
    required this._endpointsListenable,
    required this._dragInfoListenable,
    required this._scrollActivityListenable,
    required this._magnifierRectListenable,
    required this._side,
    required this._hitTopLeftFromBottom,
    required this._visualTopLeftFromBottom,
    required this._hitSize,
    required this._visualSize,
    required this._hideDraggedHandle,
    required this._hideHandlesWhileScrolling,
    required this._hideHandleBehindMagnifier,
    required this._globalToLocal,
    required this._projection,
  }) : super(null);

  ValueListenable<SelectionEndpointsInfo?> _endpointsListenable;
  ValueListenable<SelectionDragInfo?> _dragInfoListenable;
  ValueListenable<bool> _scrollActivityListenable;
  ValueListenable<Rect?> _magnifierRectListenable;
  SelectionHandleSide _side;
  Offset _hitTopLeftFromBottom;
  Offset _visualTopLeftFromBottom;
  Size _hitSize;
  Size _visualSize;
  bool _hideDraggedHandle;
  bool _hideHandlesWhileScrolling;
  bool _hideHandleBehindMagnifier;
  Offset Function(Offset global) _globalToLocal;
  Offset _childOffset = Offset.zero;
  Offset _unitAnchor = Offset.zero;
  SelectionChromeProjection? _projection;
  bool _layoutDeferred = false;

  set endpointsListenable(ValueListenable<SelectionEndpointsInfo?> value) {
    if (identical(_endpointsListenable, value)) return;
    if (attached) _endpointsListenable.removeListener(_handleGeometryChanged);
    _endpointsListenable = value;
    if (attached) _endpointsListenable.addListener(_handleGeometryChanged);
    markNeedsLayout();
  }

  set dragInfoListenable(ValueListenable<SelectionDragInfo?> value) {
    if (identical(_dragInfoListenable, value)) return;
    if (attached) _dragInfoListenable.removeListener(_handleGeometryChanged);
    _dragInfoListenable = value;
    if (attached) _dragInfoListenable.addListener(_handleGeometryChanged);
    markNeedsLayout();
  }

  set scrollActivityListenable(ValueListenable<bool> value) {
    if (identical(_scrollActivityListenable, value)) return;
    if (attached) _scrollActivityListenable.removeListener(_handleGeometryChanged);
    _scrollActivityListenable = value;
    if (attached) _scrollActivityListenable.addListener(_handleGeometryChanged);
    markNeedsLayout();
  }

  set magnifierRectListenable(ValueListenable<Rect?> value) {
    if (identical(_magnifierRectListenable, value)) return;
    if (attached) _magnifierRectListenable.removeListener(_handleGeometryChanged);
    _magnifierRectListenable = value;
    if (attached) _magnifierRectListenable.addListener(_handleGeometryChanged);
    markNeedsLayout();
  }

  set side(SelectionHandleSide value) {
    if (_side == value) return;
    _side = value;
    markNeedsLayout();
  }

  set hitTopLeftFromBottom(Offset value) {
    if (_hitTopLeftFromBottom == value) return;
    _hitTopLeftFromBottom = value;
    markNeedsLayout();
  }

  set visualTopLeftFromBottom(Offset value) {
    if (_visualTopLeftFromBottom == value) return;
    _visualTopLeftFromBottom = value;
    markNeedsLayout();
  }

  set hitSize(Size value) {
    if (_hitSize == value) return;
    _hitSize = value;
    markNeedsLayout();
  }

  set visualSize(Size value) {
    if (_visualSize == value) return;
    _visualSize = value;
    markNeedsLayout();
  }

  set hideDraggedHandle(bool value) {
    if (_hideDraggedHandle == value) return;
    _hideDraggedHandle = value;
    markNeedsLayout();
  }

  set hideHandlesWhileScrolling(bool value) {
    if (_hideHandlesWhileScrolling == value) return;
    _hideHandlesWhileScrolling = value;
    markNeedsLayout();
  }

  set hideHandleBehindMagnifier(bool value) {
    if (_hideHandleBehindMagnifier == value) return;
    _hideHandleBehindMagnifier = value;
    markNeedsLayout();
  }

  set chromeGlobalToLocal(Offset Function(Offset global) value) {
    if (identical(_globalToLocal, value)) return;
    _globalToLocal = value;
    markNeedsLayout();
  }

  set projection(SelectionChromeProjection? value) {
    if (identical(_projection, value)) return;
    _projection = value;
    layer = null;
    markNeedsLayout();
  }

  @override
  bool get alwaysNeedsCompositing => _projection != null || super.alwaysNeedsCompositing;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _endpointsListenable.addListener(_handleGeometryChanged);
    _dragInfoListenable.addListener(_handleGeometryChanged);
    _scrollActivityListenable.addListener(_handleGeometryChanged);
    _magnifierRectListenable.addListener(_handleGeometryChanged);
  }

  @override
  void detach() {
    _endpointsListenable.removeListener(_handleGeometryChanged);
    _dragInfoListenable.removeListener(_handleGeometryChanged);
    _scrollActivityListenable.removeListener(_handleGeometryChanged);
    _magnifierRectListenable.removeListener(_handleGeometryChanged);
    layer = null;
    super.detach();
  }

  void _handleGeometryChanged() {
    if (!attached) return;
    if (owner?.debugDoingLayout ?? false) {
      if (_layoutDeferred) return;
      _layoutDeferred = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _layoutDeferred = false;
        if (attached) markNeedsLayout();
      });
      return;
    }
    markNeedsLayout();
  }

  SelectionHandleEndpoint? get _endpoint {
    final endpoints = _endpointsListenable.value;
    if (endpoints == null) return null;
    return _side == SelectionHandleSide.start ? endpoints.start : endpoints.end;
  }

  bool get _visible {
    final endpoint = _endpoint;
    if (endpoint == null || !endpoint.visible) return false;
    final drag = _dragInfoListenable.value;
    if (drag?.kind == SelectionDragKind.longPress) return false;
    if (_hideDraggedHandle && drag?.kind == SelectionDragKind.handle && drag?.side == _side) return false;
    if (_hideHandlesWhileScrolling && _scrollActivityListenable.value) return false;
    final magnifierRect = drag == null ? null : _magnifierRectListenable.value;
    if (_hideHandleBehindMagnifier && magnifierRect != null) {
      final visualRect = Rect.fromLTWH(
        endpoint.globalBottom.dx + _visualTopLeftFromBottom.dx,
        endpoint.globalBottom.dy + _visualTopLeftFromBottom.dy,
        _visualSize.width,
        _visualSize.height,
      );
      if (magnifierRect.overlaps(visualRect)) return false;
    }
    return true;
  }

  @override
  bool paintsChild(RenderBox child) {
    if (!_visible || !super.paintsChild(child)) return false;
    final unitLayer = layer;
    return _projection == null || unitLayer is SelectionChromeUnitLayer && unitLayer.lastVisible;
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    child.layout(BoxConstraints.tight(_hitSize), parentUsesSize: true);
    final endpoint = _endpoint;
    if (endpoint == null) {
      _unitAnchor = Offset.zero;
      _childOffset = Offset.zero;
    } else if (_projection == null) {
      _unitAnchor = Offset.zero;
      _childOffset = _globalToLocal(endpoint.globalBottom + _hitTopLeftFromBottom);
    } else {
      _unitAnchor = _globalToLocal(endpoint.globalBottom);
      _childOffset = _unitAnchor + _hitTopLeftFromBottom;
    }
    (child.parentData! as BoxParentData).offset = _childOffset;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !_visible) return;
    final projection = _projection;
    if (projection == null) {
      context.paintChild(child, offset + _childOffset);
      return;
    }
    var unitLayer = layer;
    if (unitLayer is! SelectionChromeUnitLayer) {
      unitLayer = SelectionChromeUnitLayer(
        transformLink: projection.transformLink,
        anchor: _unitAnchor,
        screenOffset: Offset.zero,
        screenRectFromAnchor: _hitTopLeftFromBottom & _hitSize,
      );
      layer = unitLayer;
    } else {
      unitLayer
        ..transformLink = projection.transformLink
        ..anchor = _unitAnchor
        ..screenOffset = Offset.zero
        ..screenRectFromAnchor = _hitTopLeftFromBottom & _hitSize;
    }
    context.pushLayer(
      unitLayer,
      (paintingContext, layerOffset) => paintingContext.paintChild(child, layerOffset + _childOffset),
      offset,
      childPaintBounds: const Rect.fromLTRB(
        double.negativeInfinity,
        double.negativeInfinity,
        double.infinity,
        double.infinity,
      ),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null || !_visible) return false;
    final unitLayer = layer;
    if (_projection != null && unitLayer is SelectionChromeUnitLayer) {
      if (!unitLayer.lastVisible) return false;
      return result.addWithPaintTransform(
        transform: unitLayer.getLastTransform(),
        position: position,
        hitTest: (result, transformed) => result.addWithPaintOffset(
          offset: _childOffset,
          position: transformed,
          hitTest: (result, transformed) => child.hitTest(result, position: transformed),
        ),
      );
    }
    return result.addWithPaintOffset(
      offset: _childOffset,
      position: position,
      hitTest: (result, transformed) => child.hitTest(result, position: transformed),
    );
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final unitLayer = layer;
    if (_projection == null || unitLayer is! SelectionChromeUnitLayer) {
      super.applyPaintTransform(child, transform);
      return;
    }
    final unitTransform = unitLayer.getLastTransform();
    if (unitTransform != null) transform.multiply(unitTransform);
    transform.translateByDouble(_childOffset.dx, _childOffset.dy, 0.0, 1.0);
  }
}

/// 被拖端点的焦点几何。
typedef SelectionMagnifierFocus = ({double caretX, SelectionLineGeometry line});

/// 返回当前被拖端点的焦点几何。
typedef SelectionMagnifierLineGeometryProvider = SelectionMagnifierFocus? Function();

/// behavior 驱动的选区 magnifier 层。
class SelectionMagnifierView extends StatefulWidget {
  /// 创建。
  const SelectionMagnifierView({
    super.key,
    required this.endpointsListenable,
    required this.dragInfoListenable,
    required this.lineGeometryProvider,
    this.globalToLocal = _identityGlobalToLocal,
    required this.magnifierRectSink,
    required this.behavior,
    this.active = true,
    this.transition,
  });

  /// 端点几何通道。
  final ValueListenable<SelectionEndpointsInfo?> endpointsListenable;

  /// 拖动状态通道。
  final ValueListenable<SelectionDragInfo?> dragInfoListenable;

  /// 被拖端点的行几何 provider。
  final SelectionMagnifierLineGeometryProvider lineGeometryProvider;

  /// 全局坐标到本地坐标的换算器。
  final Offset Function(Offset global) globalToLocal;

  /// 当前 magnifier 矩形输出通道。
  final ValueNotifier<Rect?> magnifierRectSink;

  /// 生效的平台 behavior。
  final ElSelectionBehavior behavior;

  /// 独立的放大镜外观构建配置。
  final bool active;
  final ElTransition? transition;

  @override
  State<SelectionMagnifierView> createState() => _SelectionMagnifierViewState();
}

class _SelectionMagnifierViewState extends State<SelectionMagnifierView> {
  bool _setStateDeferred = false;

  @override
  void initState() {
    super.initState();
    _listen(widget);
  }

  @override
  void didUpdateWidget(covariant SelectionMagnifierView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _unlisten(oldWidget);
    _listen(widget);
  }

  @override
  void dispose() {
    _unlisten(widget);
    if (widget.magnifierRectSink.value != null) {
      widget.magnifierRectSink.value = null;
    }
    super.dispose();
  }

  void _listen(SelectionMagnifierView source) {
    source.dragInfoListenable.addListener(_handleSourceChanged);
    source.endpointsListenable.addListener(_handleSourceChanged);
  }

  void _unlisten(SelectionMagnifierView source) {
    source.dragInfoListenable.removeListener(_handleSourceChanged);
    source.endpointsListenable.removeListener(_handleSourceChanged);
  }

  void _handleSourceChanged() {
    if (!mounted) return;
    _safeSetState();
  }

  void _safeSetState([VoidCallback? fn]) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks ||
        phase == SchedulerPhase.transientCallbacks) {
      if (fn != null) fn();
      if (_setStateDeferred) return;
      _setStateDeferred = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _setStateDeferred = false;
        if (mounted) setState(() {});
      });
      return;
    }
    setState(fn ?? () {});
  }

  MagnifierInfo? _resolveInfo() {
    if (!widget.active) return null;
    final drag = widget.dragInfoListenable.value;
    final focus = drag == null ? null : widget.lineGeometryProvider();
    if (drag == null || focus == null || focus.line.lineHeight <= 0.0) return null;
    final line = focus.line;
    return MagnifierInfo(
      globalGesturePosition: drag.globalPosition,
      caretRect: Rect.fromLTWH(focus.caretX - 1.0, line.lineTop, 2.0, line.lineHeight),
      currentLineBoundaries: Rect.fromLTWH(
        line.lineLeft,
        line.lineTop,
        line.lineRight - line.lineLeft,
        line.lineHeight,
      ),
      fieldBounds: widget.endpointsListenable.value?.fieldBounds ?? (Offset.zero & MediaQuery.sizeOf(context)),
    );
  }

  void _publishRect(Rect? rect) {
    final sink = widget.magnifierRectSink;
    if (sink.value == rect) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && sink.value != rect) sink.value = rect;
    });
  }

  @override
  Widget build(BuildContext context) {
    return selection_magnifier.SelectionMagnifier(
      info: _resolveInfo(),
      behavior: widget.behavior,
      transition: widget.transition,
      trackPointerImmediately: widget.dragInfoListenable.value?.kind == SelectionDragKind.caret,
      builder: (context, magnifier) {
        if (magnifier == null) {
          _publishRect(null);
          return const SizedBox.shrink();
        }
        // 跟随动画先更新采样信息，尺寸、位置和遮挡范围采用同一次构建结果。
        final rect = magnifier.rect;
        _publishRect(rect);
        final localTopLeft = widget.globalToLocal(rect.topLeft);
        final visual = IgnorePointer(child: magnifier.child);
        final projection = SelectionChromeProjectionScope.maybeOf(context);
        if (projection != null) {
          return SelectionChromeUnitPositioner(
            projection: projection,
            anchor: localTopLeft,
            childSize: rect.size,
            child: visual,
          );
        }
        return Positioned(
          left: localTopLeft.dx,
          top: localTopLeft.dy,
          width: rect.width,
          height: rect.height,
          child: visual,
        );
      },
    );
  }
}
