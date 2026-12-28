part of '../element/element.dart';

/// 焦点来源判定与焦点对象的创建、更换、释放。
extension _FocusSources on DivElement {
  /// 直接嵌套的 Div 之间没有 Focus Widget。即使子声明复用，也要迁移原生焦点挂点。
  void _syncParentFocus(FocusNode? parent) {
    if (identical(parent, _parentFocus)) return;
    _parentFocus = parent;
    final local = _focus;
    if (local != null) {
      local.reparent();
    } else if (_child case final DivElement child) {
      child._syncParentFocus(parent);
    } else if (_child != null) {
      markContentNeedsBuild();
    }
  }

  /// 样式里出现 onFocus / onFocusVisible：这是要被聚焦的节点，而不是只给后代
  /// 高亮的壳。
  static final int _focusableVariantMask = (1 << DivState.focused.index) | (1 << DivState.focusVisible.index);

  /// onFocusWithin：只要记录“自身或后代持焦”，不参与指针认领。
  static final int _focusVariantMask = _focusableVariantMask | (1 << DivState.focusWithin.index);

  /// 需要焦点对象的来源：自动聚焦、显式节点、样式焦点变体（含嵌套在 onDark 等变体内的
  /// 声明，用 mask 判定）、可点且可键盘激活的控件。都没有时不创建。
  bool get _needsFocus =>
      widget.autofocus ||
      widget.focusNode != null ||
      (StyleVariants.variantStatesMaskOf(_style) & _focusVariantMask) != 0 ||
      _isKeyboardControl;

  /// 该节点是否要被用户聚焦（可点击认领、暴露语义）。
  ///
  /// 只看自动聚焦、显式节点、onFocus / onFocusVisible 变体和键盘控件：只有 onFocusWithin
  /// 变体的壳节点只做“后代持焦”的高亮，不制造聚焦落点。
  bool get _interactiveFocus =>
      widget.autofocus ||
      widget.focusNode != null ||
      (StyleVariants.variantStatesMaskOf(_style) & _focusableVariantMask) != 0 ||
      _isKeyboardControl;

  /// 可点击且启用键盘激活的控件参与焦点遍历。监听冒泡的按键不创建额外焦点。
  bool get _isKeyboardControl {
    final event = _input?.event;
    return event != null && event.onTap != null && event.keyboardActivation != .none;
  }

  /// 按当前声明同步焦点：没有来源时不创建，来源全部撤掉时释放并退回零焦点状态。
  void _syncFocus() {
    var focus = _focus;
    if (!_needsFocus) {
      if (focus == null) return;
      focus.dispose();
      return;
    }
    final desired = widget.focusNode;
    // 三种替换场景：首次创建、调用方换节点、调用方摘掉节点回落到内部节点。
    if (focus == null || (desired != null && !identical(desired, focus.node)) || (desired == null && !focus.ownsNode)) {
      focus?.dispose();
      focus = _focus = _DivFocus(this, desired);
      focus.sync(nodeChanged: true);
    } else {
      focus.sync(nodeChanged: false);
    }
    _syncAutofocus();
  }

  /// 交给作用域排队处理，不用帧后 requestFocus 抢占已有焦点。
  void _syncAutofocus() {
    final focus = _focus;
    if (_didAutofocus ||
        !widget.autofocus ||
        focus == null ||
        !_isActiveInTree ||
        disabled ||
        !focus.node.canRequestFocus) {
      return;
    }
    FocusScope.of(this).autofocus(focus.node);
    _didAutofocus = true;
  }
}

/// 一个视图的焦点集成：节点挂接、三态同步、指针聚焦、键盘转发与焦点环登记。
///
/// 生命周期等于一个焦点节点的挂接期：视图声明焦点来源时创建，换节点时整体更换，
/// 来源撤掉或卸载时释放，因此没有焦点来源的视图不持有任何焦点状态。
final class _DivFocus implements EventFocusTarget {
  _DivFocus(this.element, FocusNode? external)
    : node = external ?? FocusNode(debugLabel: 'Div'),
      ownsNode = external == null {
    assert(++BenchmarkProbe.focusStateInstantiateCount > 0);
    node.addListener(_handleFocusChange);
    _attachment = node.attach(element);
  }

  final DivElement element;
  @override
  final FocusNode node;

  /// 节点由视图内部创建；外部节点归调用方所有，释放时不销毁。
  final bool ownsNode;

  late final FocusAttachment _attachment;

  /// 相邻 Div 直接连接焦点树。内部节点已经管理子孙开关；外部节点的开关归调用方，
  /// 仅在确实要接下一个 Div 时才为它创建独立挂点，不额外挂载 Widget。
  FocusNode? _childParent;
  FocusNode get childParent {
    if (ownsNode) return node;
    final existing = _childParent;
    if (existing != null) return existing;
    final bridge = _childParent = FocusNode(
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: !element.disabled,
      descendantsAreTraversable: !element.disabled,
    );
    bridge.attach(element).reparent(parent: node);
    return bridge;
  }

  // 字段级持有，保证节点上的安装/还原是同一实例。
  late final FocusOnKeyEventCallback _keyEventHandler = _handleKeyEvent;

  FocusOnKeyEventCallback? _previousOnKeyEvent;
  bool _keyHandlerWrapped = false;
  // null：不参与；none：有语义边界但不可聚焦。只有启用焦点的节点持有这份状态。
  Tristate? _semanticFocus;
  bool _hadPrimaryFocus = false;
  bool _hadFocusWithin = false;

  FocusRing? _ring;

  /// 外部节点的禁用兜底状态：禁用时压住 canRequestFocus，恢复时写回原值。
  bool _disabledByDiv = false;
  bool _canRequestFocusBeforeDisable = false;

  /// 当前是否接受指针聚焦：可聚焦且未禁用，随声明同步。
  bool acceptsPointer = false;

  /// 指针聚焦时的落点，供 focus 事件回调读取 localPosition。
  Offset? _pendingGlobalPosition;
  Offset? _pendingLocalPosition;

  /// 指针 down 的焦点认领状态：命中派发深→浅，最深目标先认领，浅层外壳
  /// 让位。用 pointer + timeStamp 标识一次 down，下一次 down 自动失效。
  static int? _pointerDownPointer;
  static Duration? _pointerDownTime;
  static bool _pointerDownClaimed = false;

  RenderDiv get _render => element.renderObject;

  /// 把视图当前的声明同步到焦点节点；[nodeChanged] 表示节点刚换过身份。
  void sync({required bool nodeChanged}) {
    final interactive = element._interactiveFocus;
    final disabled = element.disabled;
    _applyNodeState(interactive: interactive, disabled: disabled);
    _childParent
      ?..descendantsAreFocusable = !disabled
      ..descendantsAreTraversable = !disabled;
    if (disabled && node.hasFocus) {
      FocusUtil.unfocus(node, reason: .lifecycle);
    }
    acceptsPointer = interactive && !disabled;
    _syncKeyEventHandler();
    // 后代由 Focus 的继承关系自动重挂，不再越过原生焦点边界扫描整棵子树。
    if (nodeChanged) reparent();
    syncFocusState(force: true);
  }

  /// 同步节点上的可聚焦开关。
  ///
  /// 内部节点完全由样式决定；外部节点归调用方所有，这里只在禁用期间临时压住
  /// [FocusNode.canRequestFocus]，恢复启用时写回原值，避免偷改调用方的意图。
  void _applyNodeState({required bool interactive, required bool disabled}) {
    if (ownsNode) {
      node
        ..skipTraversal = !interactive
        ..canRequestFocus = interactive && !disabled
        ..descendantsAreFocusable = !disabled
        ..descendantsAreTraversable = !disabled;
      return;
    }
    if (disabled && !_disabledByDiv) {
      _disabledByDiv = true;
      _canRequestFocusBeforeDisable = node.canRequestFocus;
      node.canRequestFocus = false;
    } else if (!disabled && _disabledByDiv) {
      _disabledByDiv = false;
      if (_canRequestFocusBeforeDisable) node.canRequestFocus = true;
      _canRequestFocusBeforeDisable = false;
    }
  }

  // --- 键盘转发 ---------------------------------------------------------

  // 无本地回调的主焦点仍须转发按键，让逻辑祖先收到未消费的事件，因此只要持有节点就安装。
  void _syncKeyEventHandler() {
    if (!_keyHandlerWrapped) {
      // 只记一次“安装前”的 handler：之后调用方/组件可能在它之上再包一层，
      // 反复回记会互把对方记成 previous，形成无限递归（select 触发过
      // StackOverflowError）。
      _previousOnKeyEvent = node.onKeyEvent;
      _keyHandlerWrapped = true;
      node.onKeyEvent = _keyEventHandler;
      return;
    }
    if (identical(node.onKeyEvent, _keyEventHandler)) return;
    if (identical(node.onKeyEvent, _previousOnKeyEvent)) {
      // 被还原成安装前的状态（组件重置）：重新包一层。
      node.onKeyEvent = _keyEventHandler;
    }
    // 其余情况是别的层在更外层包了自己的 handler 且链着我们的：保持不动。
  }

  void _restoreKeyEventHandler() {
    if (identical(node.onKeyEvent, _keyEventHandler)) {
      node.onKeyEvent = _previousOnKeyEvent;
    }
    // 组件在更外层包过我们时链里仍留着我们的 handler，它有 mounted/identity
    // 守卫，释放后恒返回 ignored，不再强行摘链。
    _previousOnKeyEvent = null;
    _keyHandlerWrapped = false;
  }

  /// 回调调用 `preventDefault()` 或事件层认领了激活键时消费按键。
  /// 输入法专用键交还平台；其他按键保留 Flutter 默认的 Tab 和方向键遍历。
  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!element.mounted || !identical(element._focus, this)) return KeyEventResult.ignored;

    final previousResult = _previousOnKeyEvent?.call(node, event);
    if (previousResult != null && previousResult != KeyEventResult.ignored) return previousResult;

    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    return element._ensureInput().notifyKeyEvent(event)?.keyResult ?? .ignored;
  }

  // --- 指针聚焦 ---------------------------------------------------------

  /// 指针按下时认领焦点：同一次按下里最深的可聚焦视图先认领，外壳让位。
  void requestFromPointer(PointerDownEvent event, Offset localPosition) {
    if (!acceptsPointer || element.disabled) return;
    // 每次命中项拿到的是按自身坐标变换后的新事件对象，不能用身份做 down
    // 标识；pointer + timeStamp 在同一次 down 的所有命中项间稳定。
    if (_pointerDownPointer != event.pointer || _pointerDownTime != event.timeStamp) {
      _pointerDownPointer = event.pointer;
      _pointerDownTime = event.timeStamp;
      _pointerDownClaimed = false;
    }
    // 本次 down 已有更深的可聚焦视图认领（命中派发深→浅，深处先跑）：
    // 外壳让位，避免把刚交给输入框/编辑器的焦点抢回来。
    if (_pointerDownClaimed) return;
    // 后代已持焦（自身或后代 hasFocus，但主焦点在更深节点）时，本次 down
    // 的焦点归更深节点，祖先不抢。
    if (node.hasFocus && !node.hasPrimaryFocus) {
      _pointerDownClaimed = true;
      return;
    }
    if (!node.canRequestFocus) return;
    _pointerDownClaimed = true;
    if (KeepFocusScope.preservesFocus(element, node)) return;
    _requestPointerFocus(event.position, localPosition);
  }

  @override
  void requestFromEvent(EventDetails event) {
    if (!node.canRequestFocus) return;
    if (event is GestureDetails && event.pointerEvent != null) {
      _requestPointerFocus(event.globalPosition, event.localPosition);
    } else {
      FocusUtil.requestFocus(node);
    }
  }

  @override
  void unfocusFromEvent(EventDetails event) {
    FocusUtil.unfocus(node, reason: event is GestureDetails && event.pointerEvent != null ? .pointer : null);
  }

  void _requestPointerFocus(Offset globalPosition, Offset localPosition) {
    final alreadyPrimary = node.hasPrimaryFocus;
    _pendingGlobalPosition = globalPosition;
    _pendingLocalPosition = localPosition;
    element._ensureInput().rememberFocusPosition(globalPosition, localPosition);
    FocusUtil.requestFocus(node, reason: .pointer);
    if (alreadyPrimary) syncFocusState(force: true);
  }

  // --- 挂接 -------------------------------------------------------------

  /// 沿真实 Element 祖先链把节点挂到最近的焦点挂点。
  void reparent({bool activated = false}) {
    // stale attachment 防御：GlobalKey re-parent 中 deactivate/activate 之间
    // 可能有一帧 element 未 mounted 就走到这里（didChangeDependencies /
    // 上层 activate 触发）——此时 reparent 会挂到 stale parent。跳过等
    // activate 里的正规路径重来。
    if (!element.mounted || !element._isActiveInTree) return;
    _attachment.reparent(parent: element._parentFocus);
    // 原生 Focus 的持焦变化也会通知依赖；只有重挂时才需要迁移已点亮的环。
    if (activated) _ring?.updateView(element);
  }

  /// 焦点环只在键盘聚焦时登记，收起后不再持有全局路由。
  void _setRing(bool on) {
    if (on) {
      _ring ??= FocusRing(element, _retractRing);
    } else {
      _ring?.dispose();
      _ring = null;
    }
  }

  /// 指针按下（全局）或触摸形态出现时收起焦点环；焦点本身不动。
  void _retractRing() {
    if (_ring == null) return;
    _setRing(false);
    if (node.hasPrimaryFocus) syncFocusState(force: true);
  }

  // --- 节点三态同步 ---------------------------------------------------

  void _handleFocusChange() => syncFocusState();

  // 调用方持有的焦点可以比元素更长寿，换父和卸载期间不再更新已脱树的盒子。
  bool get _canSyncRender => element.mounted && element._isActiveInTree && _render.attached;

  /// 把节点的 focus / focusWithin / focusVisible 同步给 Element；[force] 时即使未变化也重发。
  void syncFocusState({bool force = false}) {
    if (!_canSyncRender) return;
    final primary = node.hasPrimaryFocus;
    final Tristate? next = !element._interactiveFocus
        ? null
        : element.disabled || !node.canRequestFocus
        ? .none
        : primary
        ? .isTrue
        : .isFalse;
    if (_semanticFocus != next) {
      _semanticFocus = next;
      _render.markNeedsSemanticsUpdate();
    }
    final primaryChanged = primary != _hadPrimaryFocus;
    if (force || primaryChanged) {
      _hadPrimaryFocus = primary;
      final globalPosition = primary ? _pendingGlobalPosition : null;
      final localPosition = primary ? _pendingLocalPosition : null;
      _pendingGlobalPosition = null;
      _pendingLocalPosition = null;
      // 一次转移的失焦、获焦通知顺序不固定，两端均读取同一份来源。
      final markedReason = FocusOrigin.reasonFor(node);
      final reason = markedReason ?? (primaryChanged ? FocusOrigin.inferred : FocusReason.lifecycle);
      // focus-visible 只认「本次聚焦来源」，不看全局 highlightMode（桌面恒为
      // traditional）。已有环位在 force 重同步时保留，指针/触摸才收起。
      if (!primary) {
        _setRing(false);
      } else if (markedReason != null || primaryChanged) {
        _setRing(reason == FocusReason.keyboard);
      }
      element.setFocus(
        primary,
        reason: reason,
        focusVisible: primary && _ring != null,
        focusWithin: node.hasFocus,
        globalPosition: globalPosition,
        localPosition: localPosition,
      );
    }
    syncWithin(force: force);
  }

  /// 子树重挂或实际换焦后，根据 Flutter 当前焦点路径刷新 focusWithin。
  void syncWithin({bool force = false}) {
    final within = node.hasFocus;
    if (force || within != _hadFocusWithin) {
      _hadFocusWithin = within;
      element.setFocusWithin(within);
    }
  }

  // --- 释放 -------------------------------------------------------------

  /// 摘下节点并把渲染层退回零焦点状态，后代归属由 Flutter 的挂点更新。
  void dispose() {
    if (node.hasPrimaryFocus) {
      // 与 Flutter FocusAttachment.detach 同口径：节点销毁时把焦点交回该 scope
      // 里上一个持焦项；默认的 scope disposition 会清空整条焦点历史，弹层内容
      // 卸载后焦点只能停在 scope 上，无法自然回落。
      FocusUtil.unfocus(node, reason: .lifecycle, disposition: .previouslyFocusedChild);
    }
    acceptsPointer = false;
    element._releaseInputIfUnused();
    // 环位与全局登记与「当前能否同步渲染状态」无关，必须无条件清掉。
    _setRing(false);
    if (_canSyncRender) {
      if (_semanticFocus != null) {
        _semanticFocus = null;
        _render.markNeedsSemanticsUpdate();
      }
      if (_hadPrimaryFocus) element.setFocus(false, reason: FocusReason.lifecycle);
      if (_hadFocusWithin) element.setFocusWithin(false);
    }
    _restoreKeyEventHandler();
    node.removeListener(_handleFocusChange);
    _childParent?.dispose();
    _attachment.detach();
    if (!ownsNode && _disabledByDiv) {
      // 禁用只临时借用外部节点的焦点资格；卸载后也要归还，不能让下个宿主继承禁用。
      _disabledByDiv = false;
      node.canRequestFocus = _canRequestFocusBeforeDisable;
      _canRequestFocusBeforeDisable = false;
    }
    if (ownsNode) node.dispose();
    if (identical(element._focus, this)) element._focus = null;
  }
}
