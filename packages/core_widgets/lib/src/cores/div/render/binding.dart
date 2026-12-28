part of 'div.dart';

/// overlay 桥接与编辑器绘制继承共用的按需级联通知器。
@internal
final class CascadeBridgeChanges extends ChangeNotifier {
  /// 发布源级联变化。
  void _publish() => notifyListeners();

  /// 最近一次视觉几何变化的版本，供按需消费者区分更新来源。
  int get geometryRevision => _geometryRevision;
  int _geometryRevision = 0;

  /// 发布变换或裁剪变化，不为无消费者的节点创建通知器。
  void _publishGeometry() {
    _geometryRevision++;
    notifyListeners();
  }
}

/// Div 的接线入口，不从公共库导出。把挂载或一次 Widget 更新收集的输入一次交给时间线，
/// 按需通知状态、变量和文本读者。使用已有节点字段，不给每个盒子另建控制器。
@internal
extension RenderDivStateAccess on RenderDiv {
  /// 仅在创建时绑定。先准备环境和父级，等 attach 后再做第一次求值。
  void bindElementHost(RenderElementHost host, {required RenderDiv? styleParent, required int environmentStates}) {
    _checkComposed();
    assert(!attached && _host == null && (environmentStates & ~StyleVariants.environmentMask) == 0);
    _host = host;
    _stateBits |= environmentStates;
    setStyleParent(styleParent);
  }

  /// 更新 Widget 的声明，在受控状态或环境状态变化时以完整配置计算过渡终点。
  ///
  /// [environmentStates] 是 Element 按样式变体从主题与断点作用域读取的状态位；[themeSwitch] 非空
  /// 表示所在主题作用域正在切换明暗，本帧的样式变化统一使用它的过渡参数。
  void updateWidgetConfiguration({
    required RenderDiv? styleParent,
    required Style? style,
    required Event? event,
    required Semantics? semantics,
    required bool disabled,
    required bool selected,
    required int environmentStates,
    required ThemeModeData? themeSwitch,
  }) {
    _checkComposed();
    // 先校验整棵声明树。失败时既不结清旧输入，也不留下半套新配置。
    StyleVariants.variantStatesMaskOf(style);
    final revision = ++_configurationRevision;
    final outer = _pendingInputs == null;
    _pendingInputs ??= 0;
    try {
      if (themeSwitch != null) _markThemeTransition(themeSwitch);
      final oldState = _stateBits;
      _stateSet(.selected, selected);
      _stateBits = (_stateBits & ~StyleVariants.environmentMask) | environmentStates;
      _statesChanged(oldState);
      // 保留旧 Event 直到取消完成。同步回调可能已换入更新的一组配置或移除本节点。
      this.disabled = disabled;
      if (revision != _configurationRevision || _isDisposing) return;
      setStyleParent(styleParent);
      this.style = style;
      this.semantics = semantics;
      this.event = event;
    } finally {
      if (outer) _flushInputs();
    }
  }

  /// 绑定逻辑样式祖先；仅跨渲染树的节点登记额外继承关系。
  void setStyleParent(RenderDiv? value) {
    _checkComposed();
    value?._checkAlive();
    if (identical(value, this)) throw StateError('不能把自己作为样式父级。');
    if (identical(_styleParent, value)) return;
    _styleParent?._styleChildren?.remove(this);
    _styleParent = value;
    if (attached) {
      _parentResolved = _bindStyleParent()?.committedResolvedStyle;
      _requestInput();
    }
  }

  /// Portal 的逻辑边优先；离树期间旧源可能已销毁，重挂时重新寻找物理父级。
  InheritableNode? _bindStyleParent() {
    final source = _styleParent;
    // 同一容器的直接孩子有相同物理父链。只复用首个孩子证实的“没有祖先”，
    // 不借用兄弟的快照或 Portal 逻辑边。手工模式与尚未接线的孩子不能作证。
    var physical = parent;
    if (source == null && physical is ContainerRenderObjectMixin) {
      final first = physical.firstChild;
      if (first is RenderDiv && first._attachedAsStyleRoot == true && identical(first.parent, physical)) return null;
    }
    while (physical != null && physical is! InheritableNode) {
      physical = physical.parent;
    }
    if (source == null || source._isDisposing) {
      _styleParent = null;
      return physical as InheritableNode?;
    }
    if (!identical(source, physical)) (source._styleChildren ??= {}).add(this);
    return source;
  }

  /// 普通 Element 创建节点时还没有子树，不为这条路径创建队列或挂载监听器。
  void _attachStyle(InheritableNode? source) {
    final firstAttach = _committed == null;
    _eventDispatcher?.attach();
    _parentResolved = source?.committedResolvedStyle;
    // 首次提交的回调就可能同步改父级。可以接收新变化，但挂载本身不做过渡。
    _attachedAsStyleRoot = source == null;
    // 明暗与断点位已由 Element 在挂载前写入，首挂只级联一次；
    // 重挂时重建动画时钟并回落目标值，不能保留摘树前的过渡采样。
    _reresolve(mounting: true);
    _listenToClipper(_committedResolved.box.clipPath);
    _content?.attach();
    // 路由返回和 GlobalKey 换父会重挂保留节点，入场只属于节点首次出现。
    if (firstAttach && _style?.starting != null) _maybeStartEnterTransitions();
    if (firstChild != null || (_styleChildren?.isNotEmpty ?? false)) {
      _visitNearestDescendants<RenderDiv>((child) {
        if (child._waitingForStyle) child._attachStyle(this);
      });
    }
  }

  /// 收齐输入后才提交，先更新画面值再发布状态。重入写入只合并到下一次，而不递归通知。
  void _flushInputs() {
    try {
      while (_pendingInputs != 0 && !_isDisposing) {
        final resolve = _pendingInputs == RenderDiv._resolveInput;
        _pendingInputs = 0;
        if (resolve && attached && _styleAttached) _reresolve();
        if (_isDisposing || _pendingInputs != 0) continue;
        _stateSource?.updateNodeStateBits(_stateBits);
        if (_pendingInputs == 0) _cascadeBridgeChanges?._publish();
      }
    } finally {
      _pendingInputs = null;
    }
  }

  void _requestInput({bool resolve = true}) {
    final outer = _pendingInputs == null;
    if (_pendingInputs != RenderDiv._resolveInput) {
      _pendingInputs = resolve ? RenderDiv._resolveInput : RenderDiv._notifyInput;
    }
    if (outer) _flushInputs();
  }

  /// 事实位和样式需求分开。仅有状态读者时通知读者即可，不重新求值。
  void _statesChanged(int previous) {
    if (previous != _stateBits) _requestInput(resolve: StyleVariants.matchesDiffer(_style, previous, _stateBits));
  }

  /// 穿过普通 Render 节点，找到最近的目标后代后停止下钻。
  void _visitNearestDescendants<T>(void Function(T) visitor) {
    void visit(RenderObject child) {
      if (child is RenderDiv && child._styleParent != null && !identical(child._styleParent, this)) return;
      if (child is T) {
        visitor(child as T);
      } else {
        child.visitChildren(visit);
      }
    }

    visitChildren(visit);
    for (final child in _styleChildren?.toList(growable: false) ?? const <RenderDiv>[]) {
      // 前一个回调可以同步给后一个节点换父；快照保证迭代安全，不保证旧边仍有效。
      if (child.attached && identical(child._styleParent, this) && child is T) visitor(child as T);
    }
  }

  /// 换父后重新寻找环境，摘树期间立即静音现有时钟。
  void refreshTickerMode({bool active = true}) {
    _checkComposed();
    _tickerModeActive = active;
    _syncTickerSource();
  }

  /// 仅更新盒装饰的单位换算，不触发样式级联或布局。
  void syncDecorationPixelRatio(double? ratio) {
    _checkComposed();
    final scale = ratio == null ? null : 1 / ratio;
    if (_paintControllerOrNull?._physicalPixel == scale) return;
    _paintController._physicalPixel = scale;
    markNeedsPaint();
  }

  TextStyle get _buildTextStyle => _committedResolved.effectiveTextStyle();

  void _repaintSelectedDescendants() {
    final participant = selectionParticipantOf(this);
    if (participant != null && participant.currentSelectionRange != null) participant.markNeedsPaint();
    _visitNearestDescendants<RenderDiv>((child) => child._repaintSelectedDescendants());
  }

  /// 断开逻辑边、读者和输入。快照盒也可能作为别人的样式源。
  void _disposeBindings() {
    _styleParent?._styleChildren?.remove(this);
    _styleParent = null;
    _parentResolved = null;
    final children = _styleChildren;
    if (children != null) {
      _styleChildren = null;
      for (final child in children) {
        if (identical(child._styleParent, this)) child.setStyleParent(null);
      }
    }
    _eventDispatcher?.onTapChanged = null;
    _stateSource?.dispose();
    _stateSource = null;
    _varsBuildDeps?.dispose();
    _varsBuildDeps = null;
    _textStyleBuildDeps?.dispose();
    _textStyleBuildDeps = null;
    _selectionBuildDeps?.dispose();
    _selectionBuildDeps = null;
    _tickerModeNotifier?.removeListener(_updateTickerMode);
    _tickerModeNotifier = null;
    _host = null;
    _animDriver?.dispose();
    _animDriver = null;
    _keyframeRunner?.dispose();
    _keyframeRunner = null;
    _eventDispatcher?.dispose();
    _eventDispatcher = null;
    _cascadeBridgeChanges?.dispose();
    _cascadeBridgeChanges = null;
  }

  /// 订阅 committed 继承值与状态变化。
  CascadeBridgeChanges ensureCascadeBridgeChanges() {
    _checkAlive();
    return _cascadeBridgeChanges ??= CascadeBridgeChanges();
  }

  /// 退订可能晚于子树销毁。只碰现有对象，不为解绑反向创建通知器。
  void removeCascadeBridgeListener(VoidCallback listener) => _cascadeBridgeChanges?.removeListener(listener);

  /// 自绘宿主卸载时，即使状态源已释放也允许退订。
  void removeStateListener(VoidCallback listener) => _stateSource?.removeListener(listener);

  /// event 与状态变体都不再需要 dispatcher 时释放之，回到零开销快路径。
  void releaseEventDispatcherIfUnused() {
    final dispatcher = _eventDispatcher;
    if (dispatcher == null || dispatcher.event != null || _needsDispatcherForVariants) return;
    _disposeEventDispatcher();
  }

  /// 内容实际需要混入前景的 alpha。合成层处理时保持原色，不改写继承样式。
  int contentAlpha(ResolvedStyle style) => _resolveOpacity(style).content;

  /// 只登记基于已提交正文样式的构建依赖。
  TextStyle readTextStyleForBuild(Element reader) {
    final text = _buildTextStyle;
    final dependencies = _textStyleBuildDeps ??= VarsBuildDependents({TextStyle: text});
    dependencies.register(reader, TextStyle);
    return text;
  }

  /// 沿样式父链逐项补齐选区颜色，构建时登记实际读取的宿主。
  OnSelectionPaint resolveSelectionPaint({Element? reader}) {
    Color? background, foreground;
    for (RenderDiv? source = this; source != null; source = source.internalStyleParent) {
      final value = source._committedResolved;
      if (reader != null) {
        final dependencies = source._selectionBuildDeps ??= VarsBuildDependents({
          OnSelectionPaint: (value.selectionBackgroundColor, value.selectionColor),
        });
        dependencies.register(reader, OnSelectionPaint);
      }
      background ??= value.selectionBackgroundColor;
      foreground ??= value.selectionColor;
      if (background != null && foreground != null) break;
    }
    return background == null && foreground == null ? .empty : .new(bgColor: background, color: foreground);
  }

  /// 为编辑器等组合消费者查找本层激活的过渡，不泄露声明和内部状态位。
  Transition? transitionFor(TransitionField field) =>
      CascadeTick.firstCoveringTransition(style: _style, state: _stateBits, field: field);

  /// 官方主题桥重放指定明暗轴时沿用实际级联父链，包含 Portal 的逻辑祖先。
  RenderDiv? get internalStyleParent {
    if (_fixed) return null;
    if (_styleParent != null) return _styleParent;
    for (var p = parent; p != null; p = p.parent) {
      if (p is RenderDiv) return p;
    }
    return null;
  }

  /// 按键登记订阅，未定义的变量也要订阅，以便首次赋值后通知读者。
  Object? readVariableForBuild(Element reader, Object key, InheritedElement scope) {
    final vars = _committedResolved.vars;
    assert(_varsBuildDeps != null || ++BenchmarkProbe.varSources > 0);
    final dependencies = _varsBuildDeps ??= VarsBuildDependents(vars);
    dependencies.register(reader, key, scope);
    return vars[key];
  }

  /// 离树清理状态订阅，不为仅变量读取者创建状态源。
  void removeStateBuildDependent(Element dependent) => _stateSource?.removeBuildDependent(dependent);

  /// 当前状态位，读取不创建订阅对象。
  int get internalStateBits => _stateBits;

  /// 读取指定状态，不登记 Widget 依赖。
  bool internalStateHas(DivState state) => _stateHas(state);

  /// 第一次读取才创建状态源。在绑定首个读者之前接好按需输入和初始状态。
  DivStateSource get stateSource {
    _checkComposed();
    final existing = _stateSource;
    if (existing != null) return existing;
    assert(++BenchmarkProbe.stateSourceInstantiateCount > 0);
    final source = DivStateSource();
    source.onListenerPresenceChanged = _syncInterest;
    source.updateNodeStateBits(_stateBits);
    _stateSource = source;
    return source;
  }
}
