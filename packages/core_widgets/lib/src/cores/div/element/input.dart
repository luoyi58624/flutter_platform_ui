part of 'element.dart';

/// 只有 Element 决定需要哪些交互反馈。引擎只报告输入事实，不读取样式。
@internal
extension DivInput on DivElement {
  bool _has(DivState state) => _stateBits & (1 << state.index) != 0;

  void _set(DivState state, bool value) {
    final mask = 1 << state.index;
    _stateBits = value ? _stateBits | mask : _stateBits & ~mask;
  }

  /// 只有路径匹配发生变化时才求样式；单纯的监听只通知状态读者。
  void _statesChanged(int previous) {
    if (previous != _stateBits) _requestInput(resolve: StyleVariants.matchesDiffer(_style, previous, _stateBits));
  }

  bool get _tracksHover =>
      (StyleVariants.variantStatesMaskOf(_style) & (1 << DivState.hovered.index)) != 0 ||
      (_stateSource?.hasListenerFor(.hovered) ?? false);

  /// 改变反馈需求不触碰仍在途的业务手势。
  void _syncInterest(int changed) {
    if (changed & (1 << DivState.hovered.index) != 0) {
      if (!_tracksHover && hovered) setHover(false);
      renderObject.owner?.requestVisualUpdate();
    }
    if (changed & _dispatcherStateGate == 0 || _disposed) return;
    final input = _input;
    if (input != null) {
      if (_needsPressFeedback) {
        if (input.onTapChanged == null) {
          input.onTapChanged = setPressed;
          if (input.pressVisible) setPressed(true);
        }
      } else if (input.onTapChanged != null) {
        input.onTapChanged = null;
        setPressed(false);
      }
    }
    if (_needsInput) {
      _ensureInput();
    } else {
      _releaseInputIfUnused();
    }
  }

  static final int _dispatcherStateGate =
      (1 << DivState.pressed.index) |
      (1 << DivState.focused.index) |
      (1 << DivState.focusVisible.index) |
      (1 << DivState.focusWithin.index);

  bool get _needsInput =>
      _stateSource?.hasListenerFor(.pressed) == true ||
      (StyleVariants.variantStatesMaskOf(_style) & _dispatcherStateGate) != 0;

  bool get _needsPressFeedback =>
      _stateSource?.hasListenerFor(.pressed) == true ||
      (StyleVariants.variantStatesMaskOf(_style) & (1 << DivState.pressed.index)) != 0;

  /// 永久卸载先断开按压反馈。dispose 会同步结清旧手势，不能再回写或请求重绘。
  void _disposeInput() {
    _input?.onTapChanged = null;
    _input?.dispose();
    _input = null;
  }

  /// 在树上退订时，业务手势优先。先让出本节点的引用，不在取消后覆盖新输入。
  void _releaseInputIfUnused() {
    final dispatcher = _input;
    if (_disposed || dispatcher == null || dispatcher.event != null || _needsInput) return;
    _input = null;
    dispatcher.dispose();
    renderObject.markNeedsPaint();
  }

  /// 同一份声明也可能是取消回调对在途写入的覆盖，交给事件引擎判断。
  void _updateEvent(Event? next) {
    final input = _input;
    if (next != null) {
      (input ?? _ensureInput()).event = next;
    } else if (input != null && input.event != null) {
      // 只有实际撤掉声明才检查释放；焦点按需创建的输入本来就没有 Event。
      input.event = null;
      if (identical(_input, input)) _releaseInputIfUnused();
    }
  }

  /// 一只盒子至多绑定一个引擎。坐标和命中复核由真实 RenderBox 计算。
  EventEngin _ensureInput() {
    _checkAlive();
    final existing = _input;
    if (existing != null) return existing;
    final box = renderObject;
    final input = _input = EventEngin(box, null);
    if (_needsPressFeedback) input.onTapChanged = setPressed;
    input.contentOrigin = () => box.contentOrigin;
    input.localPositionResolver = (target, position, _) => (target as RenderDiv).globalToContent(position);
    input.hitBoundsContainsGlobal = box.containsGlobalPoint;
    box.markNeedsPaint();
    return input;
  }

  void _handlePointerBoundary(PointerEvent event) {
    if (_disposed || disabled) return;
    final input = _input;
    if (event is PointerEnterEvent && input?.event?.onPointerEnter != null) {
      input!.handlePointerEnter(event);
    } else if (event is PointerExitEvent && input?.event?.onPointerExit != null) {
      input!.handlePointerExit(event);
    }
    if (!_disposed && _tracksHover) setHover(event is PointerEnterEvent);
  }

  void _setVisualState(DivState state, bool value) {
    _checkAlive();
    if (value && disabled && (state == .pressed || state == .hovered)) return;
    if (_has(state) == value) return;
    final previous = _stateBits;
    if (state == .hovered) {
      final box = renderObject as _DivBox;
      box.hoverEntryBounds = value ? box.boxOrigin & box.boxSize : null;
    }
    _set(state, value);
    _statesChanged(previous);
  }

  void setHover(bool value) => _setVisualState(.hovered, value);

  /// 触摸滑选与事件派发器复用同一条按压反馈线。
  void setPressed(bool value) {
    if (_has(.pressed) == value) return;
    final before = targetStyle;
    _setVisualState(.pressed, value);
    if (value && pressed) _timeline?._trackPress(before);
  }

  /// 设置自身主焦点状态。由 Element 层 FocusNode listener 驱动。
  ///
  /// [focusVisible]：本次聚焦是否为"应显示焦点指示"的形态（CSS
  /// `:focus-visible`）——Element 按所属 View 的导航输入状态同步；输入方式
  /// 改变时可在同一持焦节点上更新，失焦随 focus 位一起清零。
  void setFocus(
    bool v, {
    FocusReason reason = FocusReason.programmatic,
    Offset? globalPosition,
    Offset? localPosition,
    bool focusVisible = false,
    bool focusWithin = false,
  }) {
    _checkAlive();
    final previous = _stateBits;
    final stateChanged = _has(.focused) != v;
    _set(.focused, v);
    _set(.focusVisible, v && focusVisible);
    _set(.focusWithin, v || focusWithin);
    _statesChanged(previous);
    if (stateChanged && _has(.focused) == v) {
      _input?.notifyFocusChanged(v, reason: reason, globalPosition: globalPosition, localPosition: localPosition);
    }
  }

  /// 自身拥有主焦点时必然也在焦点路径上。
  void setFocusWithin(bool v) => _setVisualState(.focusWithin, v || _has(.focused));

  /// 先关输入再由旧事件结清整个子树，解除禁用不恢复过期的按压或悬停。
  void _changeDisabled(bool value) {
    if (disabled == value) return;
    final previous = _stateBits;
    _set(.disabled, value);
    if (value) {
      _set(.hovered, false);
      _set(.pressed, false);
      (renderObject as _DivBox).hoverEntryBounds = null;
      // 松手后可能只剩独立的视觉反馈，即使没有 onDisabled 声明也要撤销。
      if (_timeline?._pressFields.isNotEmpty ?? false) _requestInput();
    }
    _statesChanged(previous);
    renderObject.markNeedsPaint();
    if (value) EventEngin.cancelSubtree(renderObject);
  }

  bool readStateForBuild(Element reader, DivState state) {
    stateSource.dependOnBits(reader, 1 << state.index);
    return _has(state);
  }

  /// 只在第一次读取时创建，退订不会反过来分配状态源。
  DivStateSource get stateSource {
    _checkAlive();
    final existing = _stateSource;
    if (existing != null) return existing;
    assert(++BenchmarkProbe.stateSourceInstantiateCount > 0);
    final source = DivStateSource();
    source.onListenerPresenceChanged = _syncInterest;
    source.updateNodeStateBits(_stateBits);
    return _stateSource = source;
  }
}
