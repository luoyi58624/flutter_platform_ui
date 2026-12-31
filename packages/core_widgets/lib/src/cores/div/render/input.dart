part of 'div.dart';

/// 声明与状态读者决定要接入的输入；串联引擎是组合方的职责。
/// 这里不解析 Style，也不为纯悬停创建 EventEngin。
extension _EventBinding on RenderDiv {
  /// 声明和读者共同决定要观察的状态；纯悬停只让 MouseTracker 刷新命中。
  void _syncInterest(int changed) {
    if (changed & (1 << DivState.hovered.index) != 0) {
      if (!_tracksHover && _stateHas(.hovered)) setHover(false);
      owner?.requestVisualUpdate();
    }
    if (changed & _dispatcherStateGate != 0) _ensureDispatcherIfNeededForVariants();
  }

  /// 反馈线不替换业务 onTap。只有引擎仍持有可见按压时才能恢复，中途不伪造 Down。
  void _ensureDispatcherIfNeededForVariants() {
    final dispatcher = _eventDispatcher;
    if (dispatcher != null) {
      if (_needsPressFeedback) {
        if (dispatcher.onTapChanged == null) {
          dispatcher.onTapChanged = setTap;
          if (dispatcher.pressVisible) setTap(true);
        }
      } else if (dispatcher.onTapChanged != null) {
        dispatcher.onTapChanged = null;
        setTap(false);
      }
    }
    if (_isDisposing) return;
    if (_needsDispatcherForVariants) {
      _ensureEventDispatcher();
    } else if (_eventDispatcher != null && event == null) {
      _disposeEventDispatcher();
    }
  }

  /// 需要 dispatcher 的状态：tap 来自按压反馈，focus 系列沿 dispatcher 父链通知。
  /// hover 由 MouseTracker 的进出回调直接维护，纯悬停节点不创建 dispatcher。
  static final int _dispatcherStateGate =
      (1 << DivState.pressed.index) |
      (1 << DivState.focused.index) |
      (1 << DivState.focusVisible.index) |
      (1 << DivState.focusWithin.index);

  /// 是否有状态变体或订阅需要 dispatcher 接收 pointer/focus 信号。
  bool get _needsDispatcherForVariants =>
      _hasTapStateListener || (StyleVariants.variantStatesMaskOf(_style) & _dispatcherStateGate) != 0;

  void _disposeEventDispatcher() {
    _eventDispatcher!.dispose();
    _eventDispatcher = null;
    markNeedsPaint();
  }

  // 原始指针和拖动订阅不隐式启动触摸反馈计时器或重新解析样式。
  bool get _needsPressFeedback =>
      _hasTapStateListener || (StyleVariants.variantStatesMaskOf(_style) & (1 << DivState.pressed.index)) != 0;

  bool get _hasTapStateListener => _stateSource?.hasListenerFor(.pressed) ?? false;

  /// 需要真实事件或按压、焦点反馈时才接线。指针坐标由盒子换算，引擎只报告事实。
  EventEngin _ensureEventDispatcher() {
    _checkComposed();
    final existing = _eventDispatcher;
    if (existing != null) return existing;
    final feedback = _needsPressFeedback;
    final d = EventEngin(this, null);
    if (feedback) d.onTapChanged = setTap;
    d.contentOrigin = () => _contentOrigin;
    d.localPositionResolver = _resolveEventLocalPosition;
    d.hitBoundsContainsGlobal = _tapBoundsContainsGlobal;
    _eventDispatcher = d;
    // 派发器的出现与移除会改变鼠标注解和光标。安排一次帧后重命中，不改变合成位。
    markNeedsPaint();
    return d;
  }

  // 仅借用存储，每次都沿当前父链重算。绝不跨输入复用坐标或保留渲染节点。
  static final _tapPath = <RenderObject>[];
  static final _tapTransform = Matrix4.identity();

  /// 与 getTransformTo(null) 一样跳过根的物理像素变换。重入及自定义宿主仍用原实现。
  Offset? _tapTranslation() {
    final path = _tapPath;
    if (path.isNotEmpty || runtimeType != RenderDiv) return MatrixUtils.getAsTranslation(getTransformTo(null));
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
  bool _tapBoundsContainsGlobal(Offset globalPosition) {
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

  Offset _resolveEventLocalPosition(RenderBox target, Offset globalPosition, PositionedEventDetails? callback) {
    if (target is RenderDiv) {
      if (callback is FocusEventDetails) {
        return callback.localPosition + target._contentOrigin;
      }
      return target.eventLocalPositionFromGlobal(globalPosition);
    }
    return target.globalToLocal(globalPosition);
  }

  Offset _focusLocalPositionForPointer() {
    final box = _committedResolved.box;
    final width = Dimension.parse(box.width)?.resolve(_boxSize.width);
    final height = Dimension.parse(box.height)?.resolve(_boxSize.height);
    if (width != null && height != null) {
      return Offset(width / 2, height / 2);
    }
    return _boxSize.center(Offset.zero);
  }

  void _setVisualState(DivState state, bool value) {
    _checkComposed();
    if (value && disabled && (state == .pressed || state == .hovered)) return;
    if (_stateHas(state) == value) return;
    final previous = _stateBits;
    // 在发布前保存入口，监听者同步命中查询也能避免 hover 位移抖动。
    if (state == DivState.hovered) _hoverEntryBounds = value ? _boxRect : null;
    _stateSet(state, value);
    _statesChanged(previous);
  }

  bool get _hasUserPointerEnter => _eventDispatcher?.event?.onPointerEnter != null;

  bool get _hasUserPointerExit => _eventDispatcher?.event?.onPointerExit != null;

  bool get _tracksHover =>
      (StyleVariants.variantStatesMaskOf(_style) & (1 << DivState.hovered.index)) != 0 ||
      (_stateSource?.hasListenerFor(.hovered) ?? false);

  void _handlePointerBoundary(PointerEvent event) {
    if (_isDisposing || disabled) return;
    if (event is PointerEnterEvent && _hasUserPointerEnter) {
      _eventDispatcher!.handlePointerEnter(event);
    } else if (event is PointerExitEvent && _hasUserPointerExit) {
      _eventDispatcher!.handlePointerExit(event);
    }
    if (!_isDisposing && _tracksHover) setHover(event is PointerEnterEvent);
  }
}
