// ignore_for_file: prefer_initializing_formals

part of 'index.dart';

/// 文档根：持有选区端点与成员登记，嵌套在已启用文档内时只保留焦点和快捷键作用域。
class RenderSelectionView extends RenderProxyBox
    implements
        SelectionParticipantRegistrar,
        SelectionControllerDelegate,
        MouseTrackerAnnotation,
        SelectionNestingDependent {
  RenderSelectionView({
    required SelectionSessionPolicy policy,
    Object? selectionLayer,
    SelectionChromeVisibility chromeVisibility = defaultSelectionChromeVisibility,
    required Color selectionColor,
    required Color? selectionTextColor,
    bool enabled = true,
    ElSelectionController? controller,
    this.onSelectionChanged,
    this.rootFocusNode,
    RenderBox? child,
  }) : _chromeVisibility = chromeVisibility,
       _pointerChromeVisibility = ValueNotifier(chromeVisibility),
       _selectionColor = selectionColor,
       _selectionTextColor = selectionTextColor,
       _enabled = enabled,
       _layer = selectionLayer,
       _controller = controller,
       super(child) {
    _dispatcher = EventDispatcher(this);
    _backend = _DocumentSelectionBackend(this);
    session = SelectionSession(
      _backend,
      policy: policy,
      onActivate: _activateSelection,
      onEventsChanged: () {
        if (!_disposed) _dispatcher.event = _events;
      },
    )..addListener(_scheduleSync);
    _dispatcher.event = _events;
  }

  /// 本文档登记的成员；嵌套时内容登记在最外层文档，这里为空。
  late final SelectionRegistry registry = SelectionRegistry(this);

  /// 选区端点与成员范围。
  late final SelectionDocument document = SelectionDocument(registry, onScheduleRefresh: _scheduleSync);

  /// 无状态取点。
  late final SelectionResolver resolver = SelectionResolver(this, registry);

  late final EventDispatcher _dispatcher;
  late final _DocumentSelectionBackend _backend;
  late final SelectionSession session;
  final _endpoints = ValueNotifier<SelectionEndpointsInfo?>(null);
  bool _disposed = false;
  bool _syncScheduled = false;
  bool _dispatching = false;
  bool _replayAfterLayout = false;
  bool _hitSelectableText = false;
  int _contentRevision = 0;
  (RenderSelectionView?, int, int)? _selectionSignature;
  final ValueNotifier<int> selectionChanges = ValueNotifier(0);
  String? _text;
  Matrix4? _endpointInverse;

  /// 取点累计计算过矩形的节点数。
  @visibleForTesting
  int get debugResolveVisitCount => resolver.debugVisitCount;

  /// 累计聚合选中文本的次数。
  @visibleForTesting
  int get debugTextAggregationCount => document.debugTextAggregationCount;

  /// 累计被通知范围变化的成员数。
  @visibleForTesting
  int get debugRangeNotifyCount => document.debugNotifyCount;

  /// 最近一次下发中范围变化的成员。
  @visibleForTesting
  List<SelectionParticipant> get debugLastNotifiedParticipants => document.debugLastNotified;

  void _activateSelection(SelectionActivation activation, SelectionHit? hit, PointerDeviceKind? kind) {
    _pointerScope = _nestedRootAt(hit?.source);
    _claimFocus(hit?.source);
    _scheduleSync();
  }

  ElSelectionBehavior get selectionBehavior => session.policy.behavior;
  set selectionPolicy(SelectionSessionPolicy value) {
    session.policy = value;
    _dispatcher.event = _events;
  }

  bool _enabled;
  @override
  bool get selectionEnabled => _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    // 嵌套根退出时内容改登记到自己（已禁用则不登记），外层其余内容的选区可以保留。
    if (!value && _host == null) clearSelection();
    _enabled = value;
    _updateHost();
    _updateDescendantRoots();
    reattachSelectionParticipantsInSubtree(this);
  }

  /// 本根开关或浮层变化后，最近的后代文档根重新确定是否并入（独立期间它们不在 [_nested] 里）。
  void _updateDescendantRoots() {
    void visit(RenderObject child) {
      if (child is RenderSelectionView) {
        child._updateHost();
      } else {
        child.visitChildren(visit);
      }
    }

    visitChildren(visit);
  }

  /// 所在的浮层（Overlay）；不同浮层里的文档根各自独立，弹层不并入下面的页面。
  Object? _layer;
  set selectionLayer(Object? value) {
    if (identical(value, _layer)) return;
    _layer = value;
    _updateHost();
    if (attached) _updateDescendantRoots();
  }

  RenderSelectionView? _host;
  final Set<RenderSelectionView> _nested = HashSet.identity();
  RenderSelectionView? _pointerScope;
  SelectionChromeVisibility _chromeVisibility;
  final ValueNotifier<SelectionChromeVisibility> _pointerChromeVisibility;

  ValueListenable<SelectionChromeVisibility> get chromeVisibilityListenable => _pointerChromeVisibility;

  set chromeVisibility(SelectionChromeVisibility value) {
    if (_chromeVisibility == value) return;
    _chromeVisibility = value;
    _scheduleSync();
    _host?._scheduleSync();
  }

  void _clearPointerScope(RenderSelectionView root) {
    if (!identical(_pointerScope, root)) return;
    _pointerScope = null;
    _scheduleSync();
  }

  /// 嵌套在已启用文档内时由最外层文档处理选择，本根只保留焦点和快捷键。
  bool get isNested => _host != null;

  /// 所属文档当前是否有非空选区。
  bool get hasSelection => (_host ?? this).document.hasSelection;

  @override
  bool get selectionDefersToAncestor => _host != null;

  /// 同一浮层内最近的启用文档根所在的最外层文档；中间遇到禁选边界、启用的选区岛、禁用根或浮层边界则独立。
  RenderSelectionView? _resolveHost() {
    if (!_enabled) return null;
    for (RenderObject? node = parent; node != null; node = node.parent) {
      // 选区岛内由区域自己处理选择手势，外层文档不能在这里起手，岛内的根只能独立。
      if (node is SelectionBoundary || node is RenderSelectionIsland && node.enabled) return null;
      if (node is RenderSelectionView) {
        return node._enabled && identical(node._layer, _layer) ? (node._host ?? node) : null;
      }
    }
    return null;
  }

  @override
  void selectionNestingChanged() => _updateHost();

  /// 重新确定归属；内容随之改登记到新文档，下层嵌套根跟着改认最外层文档。
  void _updateHost({bool attaching = false}) {
    final next = attaching || attached ? _resolveHost() : null;
    final previous = _host;
    if (!identical(next, previous)) {
      previous?._nested.remove(this);
      previous?._clearPointerScope(this);
      if (!attaching) session.cancel();
      _host = next;
      // 并入外层时自己的选区作废，独立期间的选区不带进外层文档。
      if (next != null) document.clear();
      _dispatcher.event = _events;
      if (!attaching) reattachSelectionParticipantsInSubtree(this);
      for (final root in _nested.toList()) {
        root._updateHost(attaching: attaching);
      }
      _scheduleSync();
    }
    next?._nested.add(this);
  }

  Color _selectionColor;
  @override
  Color get selectionColor => _selectionColor;
  set selectionColor(Color value) {
    if (_selectionColor == value) return;
    _selectionColor = value;
    _repaintSelected();
    _scheduleSync();
  }

  Color? _selectionTextColor;
  @override
  Color? get selectionTextColor => _selectionTextColor;
  set selectionTextColor(Color? value) {
    if (_selectionTextColor == value) return;
    _selectionTextColor = value;
    _repaintSelected();
  }

  bool get clearOnEsc => session.policy.clearOnEsc;
  FocusNode? rootFocusNode;
  ValueChanged<String?>? onSelectionChanged;
  bool get contextMenuOpen => session.contextMenuOpen;
  set contextMenuOpen(bool value) => session.contextMenuOpen = value;

  ElSelectionController? _controller;
  ElSelectionController? get controller => _controller;
  set controller(ElSelectionController? value) {
    if (identical(value, _controller)) return;
    _controller?._unbindDelegate(this);
    _controller = value;
    if (attached) value?._bindDelegate(this);
  }

  /// 本根内容的选中文本；嵌套时只取外层选区落在本根子树内的部分。
  String? _selectedText() {
    if (!_enabled) return null;
    final host = _host;
    return host == null ? document.selectedText() : host.document.selectedText(this);
  }

  @override
  String? get selectionInfo => _selectedText();
  @override
  String? resolveSelectionInfo() {
    final text = _selectedText();
    if (_mustDeferNotifications) {
      _scheduleSync();
    } else {
      _publishText(text);
    }
    return text;
  }

  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable => session.endpointsListenable;
  SelectionEndpointsInfo? get endpoints => session.endpointsListenable.value;
  ValueListenable<SelectionDragInfo?> get dragInfoListenable => session.dragInfoListenable;
  ValueListenable<bool> get scrollActivityListenable => session.scrollActivityListenable;
  bool get selectionUsesMobileChrome => session.mobileChrome;
  ValueListenable<bool> get mobileChromeListenable => session.mobileChromeListenable;
  Matrix4? get endpointsGlobalToLocalTransform => _endpointInverse;
  @override
  bool get isSelectionDragging => session.isPointerDragging;
  bool get isPointerDragging => session.isPointerDragging;
  bool get isHandleDragInProgress => session.isHandleDragInProgress;

  // --- 成员登记 -------------------------------------------------------------

  @override
  void registerSelectionParticipant(SelectionParticipant participant) {
    if (_disposed) return;
    // 祖先悬停等状态变化会让成员原样重复登记；只有成员或文档序真的变化，拖选中才重放指针。
    if (document.add(participant) && session.isPointerDragging) _replayAfterLayout = true;
  }

  @override
  void unregisterSelectionParticipant(SelectionParticipant participant) {
    if (_disposed) {
      registry.remove(participant);
      return;
    }
    if (document.remove(participant) && session.isPointerDragging) _replayAfterLayout = true;
  }

  @override
  TextRange? selectionRangeOf(SelectionParticipant participant) => document.rangeOf(participant);

  @override
  bool selectionIncludesTrailingBreakOf(SelectionParticipant participant) =>
      document.includesTrailingBreakOf(participant);

  @override
  void selectionParticipantContentChanged(SelectionParticipant participant, {required bool replaced}) {
    if (_disposed || !document.contentChanged(participant, replaced: replaced)) return;
    _contentRevision++;
    if (session.activePointer != null || session.isSelectionDragActive) session.contentChanged();
  }

  @override
  void selectionParticipantTextReplaced(SelectionParticipant participant) {
    if (_disposed) return;
    final member = registry.lastMemberOf(participant);
    if (member != null && document._textReplaced(member)) _textEdgeReplaced();
  }

  @override
  void restoreSelectionTextSnapshots() {
    if (!_disposed && document._restoreTextSnapshots()) _textEdgeReplaced();
  }

  void _textEdgeReplaced() {
    // 失效的手势不能重新写回旧位置；端点重合时同时撤下工具条与句柄。
    if (session.activePointer != null || session.isSelectionDragActive || document.anchor == document.focus) {
      session.contentChanged();
    }
  }

  @override
  void selectionParticipantGeometryChanged(SelectionParticipant participant) {
    if (document.hasState) _scheduleSync();
  }

  // --- 生命周期 -------------------------------------------------------------

  @override
  void attach(PipelineOwner owner) {
    // 先确定归属再挂子树，内容登记时直接进入正确的文档。
    _updateHost(attaching: true);
    super.attach(owner);
    _dispatcher.attach();
    _controller?._bindDelegate(this);
    session.attach();
    _scheduleSync();
  }

  @override
  void detach() {
    _host?._nested.remove(this);
    _host?._clearPointerScope(this);
    session.suspend();
    _dispatcher.detach(preserveEvent: true);
    super.detach();
  }

  @override
  void dispose() {
    _disposed = true;
    _host?._nested.remove(this);
    session.removeListener(_scheduleSync);
    session.dispose();
    _controller?._unbindDelegate(this);
    _dispatcher.dispose();
    _endpoints.dispose();
    selectionChanges.dispose();
    _pointerChromeVisibility.dispose();
    document._finishSelectAll();
    registry.clear();
    super.dispose();
  }

  @override
  void performLayout() {
    super.performLayout();
    document.invalidateOrder();
    _scheduleSync();
  }

  @override
  bool hitTestSelf(Offset position) => _dispatcher.hitTestSelf(position);
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    _hitSelectableText = false;
    final hit = super.hitTest(result, position: position);
    if (!hit || !_enabled || _host != null) return hit;
    for (final entry in result.path) {
      final target = entry.target;
      if (target is! RenderObject) continue;
      final participant = selectionParticipantOf(target);
      if (participant != null && participant.hasEnabledSelectionRoot && participant.lastHitShowsSelectableTextCursor) {
        _hitSelectableText = true;
        break;
      }
    }
    return hit;
  }

  @override
  PointerEnterEventListener? get onEnter => null;
  @override
  PointerExitEventListener? get onExit => null;
  @override
  bool get validForMouseTracker => attached && _enabled && _host == null;
  @override
  MouseCursor get cursor =>
      _hitSelectableText && !ScrollCursorFreeze.contains(this) ? SystemMouseCursors.text : MouseCursor.defer;
  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) => _dispatcher.handleEvent(event, entry);

  // 嵌套根的内容归外层，自己只保留键盘作用域。
  ElEvent get _events =>
      _host != null ? const ElEvent() : session.events.copyWith(onKeyDown: _keyDown, onKeyRepeat: _keyDown);

  RenderObject? _hitSource(Offset global) {
    if (!attached || !hasSize) return null;
    final result = BoxHitTestResult();
    hitTestChildren(result, position: globalToLocal(global));
    for (final entry in result.path) {
      if (entry.target is RenderObject) return entry.target as RenderObject;
    }
    return null;
  }

  bool _canStart(RenderObject? source) {
    if (source != null && !selectionGestureCanStartFrom(source, boundary: this)) return false;
    for (RenderObject? current = source; current != null && !identical(current, this); current = current.parent) {
      if (current is RenderSelectionIsland && current.enabled) return false;
      if (current is RenderSelectionView && current._host == null) return identical(current, this);
    }
    return true;
  }

  bool _isInSelectionIsland(RenderObject? source) {
    for (RenderObject? node = source; node != null && !identical(node, this); node = node.parent) {
      if (node is RenderSelectionIsland && node.enabled) return true;
    }
    return false;
  }

  /// [source] 所在的最深嵌套根；不在嵌套根内时为 null。
  RenderSelectionView? _nestedRootAt(RenderObject? source) {
    for (RenderObject? node = source; node != null && !identical(node, this); node = node.parent) {
      if (node is RenderSelectionView && identical(node._host, this)) return node;
    }
    return null;
  }

  /// 按下处最深的文档根取得焦点，快捷键从那里开始冒泡。
  void _claimFocus([RenderObject? source]) => _requestRootFocus((_nestedRootAt(source) ?? this).rootFocusNode, source);

  void _requestRootFocus(FocusNode? node, RenderObject? source) {
    if (node == null || !node.canRequestFocus) return;
    if (!_mustDeferNotifications) FocusManager.instance.applyFocusChangesIfNeeded();
    if (node.hasPrimaryFocus) return;
    // 按在持焦的后代控件上（或不经指针调用）时保留它的焦点；文档根之间、点到控件以外都按本次操作切换。
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary is! SelectionRootFocusNode && primary.ancestors.contains(node)) {
      final focused = primary.context?.findRenderObject();
      if (source == null || focused != null && _isAncestorOrSelf(focused, source)) return;
    }
    node.requestFocus();
  }

  static bool _isAncestorOrSelf(RenderObject ancestor, RenderObject node) {
    for (RenderObject? current = node; current != null; current = current.parent) {
      if (identical(current, ancestor)) return true;
    }
    return false;
  }

  KeyEventResult handleRootKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    return _handleKey(event.logicalKey) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  void _keyDown(ElKeyEventDetails event) {
    if (!_handleKey(event.logicalKey)) return;
    event.preventDefault();
    event.stopPropagation();
  }

  /// 嵌套根持焦时快捷键交给外层文档：全选只覆盖本根内容，复制与清除作用于整个选区。
  ///
  /// 焦点落在嵌套根内的控件上（例如只读编辑器）时，按键会先冒泡到外层文档，
  /// 同样按焦点所在的最深嵌套根限定全选范围。
  bool _handleKey(LogicalKeyboardKey? key) {
    if (!attached || !_enabled) return false;
    final primary = FocusManager.instance.primaryFocus;
    final focused = primary?.context?.findRenderObject();
    // OverlayPortal 保留逻辑焦点链，浮层内容的渲染树已离开下方文档。
    if (primary != rootFocusNode && focused != null && !_isAncestorOrSelf(this, focused)) return false;
    final host = _host;
    if (host != null) return host._handleScopedKey(key, scope: this);
    return _handleScopedKey(key, scope: _nestedRootAt(focused));
  }

  bool _handleScopedKey(LogicalKeyboardKey? key, {required RenderSelectionView? scope}) {
    if (!attached || !_enabled) return false;
    final keyboard = HardwareKeyboard.instance;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (key == LogicalKeyboardKey.escape && clearOnEsc && !contextMenuOpen) {
      clearSelection();
    } else if (command && key == LogicalKeyboardKey.keyA) {
      _selectAll(scope);
    } else if (command && key == LogicalKeyboardKey.keyC && resolveSelectionInfo() != null) {
      unawaited(copySelection());
    } else {
      return false;
    }
    return true;
  }

  /// 全选本根内容；嵌套根交给外层文档只选自己的子树。
  @override
  void selectAllSelection() {
    final host = _host;
    if (host != null) return host._selectAll(this);
    _selectAll(null);
  }

  /// 菜单和工具条的全选沿用最近一次按下所在的嵌套根。
  void selectAllInPointerScope() => _selectAll(_pointerScope);

  void _selectAll(RenderSelectionView? scope) {
    if (!_enabled) return;
    _requestRootFocus((scope ?? this).rootFocusNode, null);
    _dispatchWith(() {
      registry.invalidate();
      document.selectAll(scope);
    });
  }

  @override
  void clearSelection() {
    final host = _host;
    if (host != null) return host.clearSelection();
    session.clearSelection();
  }

  @override
  Future<void> copySelection() async {
    final text = resolveSelectionInfo();
    if (text != null && text.isNotEmpty) await Clipboard.setData(ClipboardData(text: text));
  }

  void _dispatchWith(VoidCallback action) {
    if (!attached || _disposed) return;
    _dispatching = true;
    try {
      action();
    } finally {
      _dispatching = false;
    }
    _syncDocument();
  }

  void _scheduleSync() {
    if (_disposed || _syncScheduled) return;
    _syncScheduled = true;
    final scheduler = SchedulerBinding.instance;
    scheduler.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (attached && !_disposed) _dispatchWith(document.refreshAfterLayout);
    });
    if (scheduler.schedulerPhase == SchedulerPhase.idle) scheduler.ensureVisualUpdate();
  }

  void _publishText(String? text) {
    if (_disposed) return;
    final changed = text != _text;
    _text = text;
    _controller?._updateSelection(text);
    // 控制器监听可能同步建立另一处选区，此处只发布当前仍有效的结果。
    if (!_disposed && changed && text == _text) onSelectionChanged?.call(text);
  }

  bool get _hasTextConsumers => onSelectionChanged != null || (_controller?._hasObservers ?? false);

  bool get _mustDeferNotifications => switch (SchedulerBinding.instance.schedulerPhase) {
    SchedulerPhase.persistentCallbacks ||
    SchedulerPhase.transientCallbacks ||
    SchedulerPhase.midFrameMicrotasks => true,
    _ => false,
  };

  void _flushObservedText() {
    if (_mustDeferNotifications) {
      _scheduleSync();
      return;
    }
    if (_hasTextConsumers) _publishText(_selectedText());
    for (final root in _nested) {
      if (root._hasTextConsumers) root._publishText(root._selectedText());
    }
  }

  void _syncDocument() {
    if (!attached || _disposed || !hasSize) return;
    if (_mustDeferNotifications) {
      _scheduleSync();
      return;
    }
    if (_replayAfterLayout && session.isPointerDragging && session.lastGlobal != null) {
      // 拖选中成员增减时按最后的指针位置重新取点。
      _replayAfterLayout = false;
      session.syncSelectionAfterLayout();
      return;
    }
    _replayAfterLayout = false;
    document.refresh();
    // 内层读取所属文档的选区，切换归属时即使本地修订号相同也要刷新订阅。
    final signature = (_host, document.revision, _contentRevision);
    if (signature != _selectionSignature) {
      _selectionSignature = signature;
      session.syncSelectionOwnership(hasRange: _enabled && _host == null && document.hasSelection);
      if (_disposed || !attached || signature != _selectionSignature) return;
      selectionChanges.value++;
      _flushObservedText();
      if (_disposed || !attached || signature != _selectionSignature) return;
    }
    _pointerChromeVisibility.value = _pointerScope?._chromeVisibility ?? _chromeVisibility;
    final edges = _enabled ? document.orderedEdges() : null;
    if (edges == null) {
      if (_endpoints.value != null) _endpoints.value = null;
      return;
    }
    final start = _endpoint(edges.$1, SelectionHandleSide.start);
    final end = _endpoint(edges.$2, SelectionHandleSide.end);
    final next = SelectionEndpointsInfo(
      start: start,
      end: end,
      devicePixelRatio: _devicePixelRatio,
      dockViewport: start.visible || end.visible ? null : _toolbarViewport(edges.$1, edges.$2),
    );
    final inverse = getTransformTo(null);
    if (inverse.invert() != 0) _endpointInverse = inverse;
    if (_endpoints.value != next) _endpoints.value = next;
    session.geometryChanged();
  }

  double get _devicePixelRatio {
    RenderObject? root = this;
    while (root != null) {
      if (root is RenderView) return root.flutterView.devicePixelRatio;
      root = root.parent;
    }
    return ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1;
  }

  static SelectionCaretGeometry _caretOf(SelectionParticipant participant, int offset) {
    final caret = participant.hasSize ? participant.selectionCaretGeometryAt(offset) : null;
    if (caret != null) return caret;
    // 原子内容（图片等）没有字形：框前取左缘，框后取右缘，整盒高即行高。
    final bounds =
        participant.selectionHitTestBounds ?? (participant.hasSize ? Offset.zero & participant.size : Rect.zero);
    final end = offset > 0 && offset >= participant.selectionTextLength;
    return SelectionCaretGeometry(
      position: Offset(end ? bounds.right : bounds.left, bounds.top),
      lineHeight: bounds.height,
    );
  }

  SelectionHandleEndpoint _endpoint(SelectionEndpoint edge, SelectionHandleSide side) {
    final participant = edge.member.participant;
    if (participant == null || !participant.attached || !participant.hasSize) {
      // 只隐藏离屏的一端，另一端仍可拖动，并继续沿同一个滚动链更新。
      return SelectionHandleEndpoint(
        side: side,
        globalPosition: Offset.zero,
        lineHeight: 0,
        visible: false,
        textDirection: TextDirection.ltr,
      );
    }
    final transform = participant.box.getTransformTo(null);
    final caret = _caretOf(participant, edge.offset);
    final global = MatrixUtils.transformPoint(transform, caret.position);
    final caretRect = MatrixUtils.transformRect(
      transform,
      Rect.fromLTWH(caret.position.dx - 1, caret.position.dy, 2, caret.lineHeight),
    );
    var viewport =
        selectionClipToAncestors(
          participant.box,
          MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size),
        ) ??
        Rect.zero;
    // 自绘可选内容（例如只读编辑器）自己裁剪内部滚动，端点滚出它的范围时句柄同样不可见。
    final clip = participant.selectionEndpointClip;
    if (clip != null && !viewport.isEmpty) viewport = viewport.intersect(MatrixUtils.transformRect(transform, clip));
    return SelectionHandleEndpoint(
      side: side,
      globalPosition: global,
      lineHeight: caret.lineHeight,
      visible: viewport.overlaps(caretRect),
      textDirection: participant.selectionTextDirection,
      handleColor: participant.effectiveSelectionBgColor.withAlpha(255),
    );
  }

  Rect _toolbarViewport(SelectionEndpoint start, SelectionEndpoint end) {
    final startSource = start.member.scrollSource ?? this;
    final endSource = end.member.scrollSource ?? this;
    final endViewports = SelectionAutoScrollController.scrollAncestorsOf(endSource);
    ScrollViewport? commonViewport;
    for (final viewport in SelectionAutoScrollController.scrollAncestorsOf(startSource)) {
      if (endViewports.contains(viewport)) {
        commonViewport = viewport;
        break;
      }
    }
    // 离屏段落可停止绘制，但工具条仍停靠在两端共同所属的滚动视口。
    RenderObject child = commonViewport ?? this;
    var viewport = MatrixUtils.transformRect(
      child.getTransformTo(null),
      commonViewport?.contentViewportRect ?? (Offset.zero & size),
    );
    viewport = selectionClipToAncestors(child, viewport) ?? Rect.zero;
    return viewport;
  }

  void _repaintSelected() {
    for (final participant in document._ranges.keys) {
      participant.markNeedsPaint();
    }
  }

  void beginHandleDrag(SelectionHandleSide side, Offset global, {int? pointer, PointerDeviceKind? kind}) =>
      session.beginHandleDrag(side, global, pointer: pointer, kind: kind);

  void updateHandleDrag(Offset global) => session.updateHandleDrag(global);
  void endHandleDrag() => session.endHandleDrag();

  ({bool changed, SelectionHandleSide side}) setSelectionHandleEndpoint(SelectionHandleSide side, Offset global) =>
      session.setSelectionHandleEndpoint(side, global);

  void syncSelectionAfterScrollDelta() => session.syncSelectionAfterScrollDelta();

  SelectionMagnifierFocus? magnifierLineGeometryForDrag([SelectionHandleSide? side]) {
    if (!attached) return null;
    final SelectionEndpoint? edge;
    if (side == null) {
      edge = document.focus;
    } else {
      final edges = document.orderedEdges();
      edge = edges == null ? null : (side == SelectionHandleSide.start ? edges.$1 : edges.$2);
    }
    final participant = edge?.member.participant;
    if (edge == null || participant == null || !participant.attached || !participant.hasSize) return null;
    final caret = _caretOf(participant, edge.offset);
    final line = participant.selectionLineGeometryAt(edge.offset);
    final bounds = participant.selectionHitTestBounds ?? (Offset.zero & participant.size);
    final transform = participant.getTransformTo(null);
    final top = MatrixUtils.transformPoint(transform, caret.position);
    final left = MatrixUtils.transformPoint(transform, Offset(line?.lineLeft ?? bounds.left, caret.position.dy));
    final right = MatrixUtils.transformPoint(transform, Offset(line?.lineRight ?? bounds.right, caret.position.dy));
    return (
      caretX: top.dx,
      line: SelectionLineGeometry(
        lineTop: top.dy,
        lineHeight: caret.lineHeight,
        lineLeft: left.dx,
        lineRight: right.dx,
      ),
    );
  }
}
