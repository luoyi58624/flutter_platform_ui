import 'package:flutter/foundation.dart' show ChangeNotifier, ValueListenable, internal, visibleForTesting;
import 'package:flutter/gestures.dart' show PointerEnterEvent, PointerExitEvent;
import 'package:flutter/rendering.dart' hide Border, BorderStyle;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart'
    show
        KeyEvent,
        MouseCursor,
        SystemMouseCursors,
        PointerEnterEventListener,
        PointerExitEventListener,
        MouseTrackerAnnotation;

import '../../../../flutter_widgets.dart' show Element, FocusNode, InheritedElement, TickerModeData;
import '../../../events/event.dart';
import '../../../foundation/benchmark_probe.dart';
import '../../../foundation/focus/reason.dart';
import '../../../styles/style/dimension.dart';
import '../../../styles/style/resolved.dart';
import '../../../styles/style/style.dart';
import '../../selection/core/core.dart'
    show OnSelectionPaint, reattachSelectionParticipantsInSubtree, selectionParticipantOf;
import '../event/drag_pointer_lock.dart';
import '../event/engin.dart';
import '../event/pointer/path.dart';
import '../semantics/frame.dart';
import '../semantics/render_semantics.dart';
import '../semantics/semantics.dart';
import '../style/engin/bit_mask.dart';
import '../style/engin/engin.dart';
import '../style/engin/field_spec.dart';
import '../style/engin/inherited_vars.dart';
import '../style/internal/animation/driver.dart';
import '../style/internal/animation/field_animation.dart';
import '../style/internal/animation/keyframe_runner.dart';
import '../style/internal/cascade/tick.dart';
import '../style/internal/content.dart';
import '../style/internal/damage.dart';
import '../style/internal/inheritance/inheritable_node.dart';
import '../style/internal/state/state.dart';
import '../style/internal/state/vars_dependents.dart';
import '../style/theme_mode.dart' show ThemeModeData;
import 'box_painter.dart';
import 'element_host.dart';
import 'hit_bounds.dart';
import 'scroll_cursor_freeze.dart';

part '_intrinsics.dart';
part 'binding.dart';
part 'box_insets.dart';
part 'input.dart';
part 'layout_reference.dart';
part 'paint_controller.dart';
part 'test_access.dart';
part 'timeline.dart';

class _DivParentData extends ContainerBoxParentData<RenderBox> {}

/// Div 的盒布局和绘制。使用 [RenderDiv.resolved] 独立渲染，或使用 [RenderDiv.new] 组合声明与事件。
class RenderDiv extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        RenderBoxContainerDefaultsMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        _LayoutReferenceBox,
        OverflowHitBounds
    implements InheritableNode, MouseTrackerAnnotation, EventHost, EventFocusHost, EventInputHost {
  /// 组合模式：调用方提供原始声明，节点在挂载后自动处理继承、交互与动画。
  /// 只想画一份现成结果时使用 [RenderDiv.resolved]。
  RenderDiv({Style? style, Event? event, this._semantics, Object? child, bool disabled = false, bool selected = false})
    : _fixed = false {
    _style = style;
    // 构造期写入调用方控制的状态，首次级联就能命中对应变体。
    if (disabled) _stateSet(.disabled, true);
    if (selected) _stateSet(.selected, true);
    if (event != null) {
      _ensureEventDispatcher().event = event;
    } else if (style != null && !StyleVariants.isPlain(style)) {
      _ensureDispatcherIfNeededForVariants();
    }
    // 首次级联留到 attach：届时父级样式与环境状态位已就绪，只需算一次。
    if (child != null) updateContent(child);
  }

  /// 独立渲染宿主。构造后立即可读 [committedResolvedStyle]，后续只接收 [applyStyle]。
  ///
  /// 不查找样式父级，不解析声明，不接入事件或动画。调用方负责提供每一帧的样式和环境变化。
  /// [child] 可传字符串、纯文本混排等自绘载荷；Widget 和 WidgetSpan 请交给 Div。
  /// 手动管理的 RenderBox 子树使用 [add] 与 [remove]，不能当作内容载荷传入。
  RenderDiv.resolved(ResolvedStyle value, {this._semantics, Object? child}) : _fixed = true {
    updateContent(child);
    applyStyle(value);
  }

  final bool _fixed;

  /// 提交已决定的当前帧。差异由渲染对象计算，离树时也能更新；不会自动插值。
  ///
  /// 输入模式在构造时确定，混用声明与快照或向已销毁的节点写值会抛出 [StateError]。
  void applyStyle(ResolvedStyle value) {
    _checkAlive();
    if (!_fixed) throw StateError('只有 RenderDiv.resolved 可以调用 applyStyle。');
    if (_committed == value) return;
    _targetResolved = value;
    _commitResolved(value, null);
  }

  void _checkAlive() {
    if (_isDisposing) throw StateError('RenderDiv 已销毁。');
  }

  /// 入口在写入任何字段前检查，不能只依赖调试模式下的断言。
  void _checkComposed() {
    _checkAlive();
    if (_fixed) throw StateError('RenderDiv.resolved 只接收已计算的样式，请使用 applyStyle。');
  }

  // 状态只保存一份。绑定、输入与时间线由私有实现按需使用这些字段；
  // 手动模式的入口是 applyStyle → _commitResolved → layout / paint。

  Style? _style;

  // null 只表示还未提交过。即便首次提交的是 initial，后续变化也必须正常标脏。
  ResolvedStyle? _committed;
  ResolvedStyle get _committedResolved => _committed ?? ResolvedStyle.initial;

  ResolvedStyle _targetResolved = ResolvedStyle.initial;

  ResolvedStyle? _parentResolved;

  RenderDiv? _styleParent;
  Set<RenderDiv>? _styleChildren;

  /// null 尚未接线；true 表示本次挂载时已确认物理父链没有样式源。
  bool? _attachedAsStyleRoot;
  bool get _styleAttached => _attachedAsStyleRoot != null;
  bool get _waitingForStyle => attached && !_fixed && !_styleAttached;

  // null 表示空闲，0 正在收集。嵌套回调只提升待处理级别，不能降级已请求的求值。
  static const _notifyInput = 1;
  static const _resolveInput = 2;
  int? _pendingInputs;
  int _configurationRevision = 0;

  /// 主题切换当帧的统一过渡参数，帧末清除。
  ThemeModeData? _pendingThemeTransition;

  // --- 状态 -----------------------------------------------------------------

  /// 级联、事件与读取订阅共用的状态位，避免为每个节点另建包装对象。
  int _stateBits = 0;

  bool _stateHas(DivState s) => (_stateBits & (1 << s.index)) != 0;

  void _stateSet(DivState s, bool v) {
    final mask = 1 << s.index;
    _stateBits = v ? (_stateBits | mask) : (_stateBits & ~mask);
  }

  CustomClipper<Path>? _listenedClipper;

  /// 级联变化通知器；只有 overlay 桥接或编辑器绘制消费者存在时才创建。
  CascadeBridgeChanges? _cascadeBridgeChanges;

  DivStateSource? _stateSource;
  VarsBuildDependents? _varsBuildDeps;
  VarsBuildDependents? _textStyleBuildDeps;
  VarsBuildDependents? _selectionBuildDeps;

  /// 所属 Element；声明、时钟环境、换绑状态与焦点都经它按需回读，独立使用的渲染对象为空。
  RenderElementHost? _host;

  /// 获取当前节点实际持有的焦点。菜单可据此恢复焦点，无需访问内部事件宿主。
  FocusNode? get eventFocusNode => _host?.eventFocus?.node;

  @internal
  @override
  EventFocusTarget? get eventFocus => _host?.eventFocus;

  StyleAnimationDriver? _animDriver;
  // 仅动画节点懒订阅时钟环境，普通盒子不增加继承依赖。
  ValueListenable<TickerModeData>? _tickerModeNotifier;
  bool _tickerModeActive = true;

  // 订阅与退订使用同一实例方法，避免为监听额外保存闭包。
  void _updateTickerMode() {
    final value = _effectiveTickerMode;
    _animDriver?.tickerMode = value;
    _keyframeRunner?.tickerMode = value;
  }

  /// `to:auto` 必须等新 child 与父约束进入真实 layout 后再测量；这里只记待测轴。
  FieldMask _pendingAutoLengthSnapshotMask = FieldMask.empty;

  /// keyframe 动画运行时（CSS animations 通道，与 transition driver 并列）。
  /// 懒建：仅声明过 `Style.animation` 的节点付这次分配。
  KeyframeRunner? _keyframeRunner;

  @override
  bool debugValidateChild(RenderObject child) => child is RenderBox;

  /// paint 编排协作体（backgroundImage 生命周期 + backdrop layer + paint 编排）。
  _PaintController? _paintControllerOrNull;

  _PaintController get _paintController => _paintControllerOrNull ??= _PaintController(this);

  DivContent? _content;

  /// 当前按需内容模块；空盒与普通 Widget 子树不创建模块。
  DivContent? get content => _content;

  /// 当前 Element 声明，供内容和事件模块关联来源节点。
  Object? get ownerNode => _host?.widget;

  /// 更新独立内容载荷，结构切换前由 Element 撤下旧子树。
  void updateContent(Object? payload) {
    _checkAlive();
    if (_fixed) {
      DivContent.validateManual(payload, _semantics);
      if (payload != null && firstChild != null) throw StateError('请先用 remove 移除已有的 RenderBox。');
    }
    final current = _content;
    if (current != null && payload != null && DivContent.canUpdate(current, payload)) {
      current.setPayload(payload);
      return;
    }
    if (current == null && payload == null) return;
    // 新载荷可能含非法占位。校验通过、内容就绪后再释放旧模块。
    final next = DivContent.create(this, payload);
    current?.dispose();
    _content = next;
    if (_host == null && attached) next?.attach();
    if (current != null || _committedResolved.box.opacity != null) markNeedsCompositingBitsUpdate();
    markNeedsLayout();
    markNeedsSemanticsUpdate();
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

  /// 有真实事件、按压或焦点需求才创建；只有悬停时由 MouseTracker 提供输入。
  EventEngin? _eventDispatcher;
  Rect? _hoverEntryBounds;

  bool _includeFocusSemantics = false;
  bool _focusableForSemantics = false;
  bool _focusedForSemantics = false;
  Semantics? _semantics;

  int _debugLayoutCount = 0;

  // --- 公开 API ------------------------------------------------------------

  /// 当前样式。
  Style? get style => _style;

  /// 声明变化和旧反馈释放属于同一批，挂载前只记住最新声明。
  set style(Style? value) {
    _checkComposed();
    if (identical(_style, value)) return;
    if (_style == value) {
      _style = value;
      return;
    }
    final next = StyleVariants.variantStatesMaskOf(value);
    final old = StyleVariants.variantStatesMaskOf(_style);
    final outer = _pendingInputs == null;
    _pendingInputs = _resolveInput;
    try {
      _style = value;
      _explicitInheritedMaskCache = null;
      _syncInterest(old ^ next);
    } finally {
      if (outer) _flushInputs();
    }
  }

  /// layout 次数（测试用：锁定 paint-only 字段不触发 layout）。
  int get debugLayoutCount => _debugLayoutCount;

  // --- event 接入 ----------------------------------------------------------

  /// 当前事件配置。
  Event? get event => _eventDispatcher?.event;

  /// 事件配置推送（element / 宿主共用）：非 null 懒建 dispatcher 并绑定；
  /// 置 null 后由内部焦点宿主按需回收派发器。
  set event(Event? value) {
    _checkComposed();
    final current = _eventDispatcher?.event;
    if (identical(current, value)) return;
    if (value == null) {
      // 先结清旧业务事件。取消回调可能在同一个入口装上新声明，此时不能销毁它。
      _eventDispatcher?.event = null;
      releaseEventDispatcherIfUnused();
      return;
    }
    // 同构闭包换值零失效；事件光标变化由 dispatcher 调度鼠标刷新。
    // 事件配置不影响 layer 结构与合成需求（合成位由
    // backdropFilter/filter 单独承担），内联 Event 每次 rebuild 新实例
    // 走到这里不该付脏位上溯。dispatcher 从无到有由 [_ensureEventDispatcher]
    // 统一补 paint 失效。
    _ensureEventDispatcher().event = value;
  }

  /// 当前语义配置。
  Semantics? get semantics => _semantics;

  /// 语义配置推送，变更标 semantics 脏。
  set semantics(Semantics? value) {
    _checkAlive();
    if (_fixed) DivContent.validateManual(_content?.payload, value);
    if (_semantics == value) return;
    _semantics = value;
    markNeedsSemanticsUpdate();
  }

  /// 从 Element 层转发聚焦节点收到的键盘事件。
  KeyEventDetails? dispatchKeyEvent(KeyEvent event) => _ensureEventDispatcher().notifyKeyEvent(event);

  /// Element 层请求点击聚焦前写入本次 pointer 全局坐标。
  void rememberFocusEventPosition(Offset globalPosition, Offset localPosition) {
    _ensureEventDispatcher().rememberFocusPosition(globalPosition, localPosition);
  }

  /// Event 使用内容盒坐标作为 localPosition，和样式声明的 width/height 对齐。
  Offset eventLocalPositionFromGlobal(Offset globalPosition) {
    final position = globalToLocal(globalPosition) - _contentOrigin;
    return _pixelShift == Offset.zero ? position : position - _pixelShift;
  }

  /// 同步焦点语义配置。
  void setFocusSemantics({required bool includeSemantics, required bool focusable, bool focused = false}) {
    _checkComposed();
    final focusedForSemantics = focusable && focused;
    if (_includeFocusSemantics == includeSemantics &&
        _focusableForSemantics == focusable &&
        _focusedForSemantics == focusedForSemantics) {
      return;
    }
    _includeFocusSemantics = includeSemantics;
    _focusableForSemantics = focusable;
    _focusedForSemantics = focusedForSemantics;
    markNeedsSemanticsUpdate();
  }

  // --- 状态变体 setter -----------------------------------------------------

  /// 设置 hover 状态。
  void setHover(bool v) => _setVisualState(.hovered, v);

  /// 设置 tap 按压状态。
  void setTap(bool v) => _setVisualState(.pressed, v);

  /// 设置自身明暗状态，供直接持有节点的宿主使用；[Div] 由主题作用域驱动。
  void setDark(bool v) {
    _checkComposed();
    final previous = _stateBits;
    _stateSet(.dark, v);
    if (attached) _statesChanged(previous);
  }

  bool _pendingThemeClearScheduled = false;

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
    _checkComposed();
    final previous = _stateBits;
    final stateChanged = _stateHas(.focused) != v;
    _stateSet(.focused, v);
    _stateSet(.focusVisible, v && focusVisible);
    _stateSet(.focusWithin, v || focusWithin);
    if (_includeFocusSemantics && _focusedForSemantics != v) {
      _focusedForSemantics = v;
      markNeedsSemanticsUpdate();
    }
    _statesChanged(previous);
    if (stateChanged && _stateHas(.focused) == v) {
      _eventDispatcher?.notifyFocusChanged(
        v,
        reason: reason,
        globalPosition: globalPosition,
        localPosition: localPosition,
      );
    }
  }

  /// 自身拥有主焦点时必然也在焦点路径上。
  void setFocusWithin(bool v) => _setVisualState(.focusWithin, v || _stateHas(.focused));

  // --- 视图禁用状态与样式级联同步 -------------------------------------------

  /// 是否禁用，直接读取视图状态位。
  @override
  bool get disabled => _stateHas(.disabled);

  /// 同步禁用状态，同时结束子树输入并刷新禁用样式。
  set disabled(bool value) {
    _checkComposed();
    if (disabled == value) return;
    final outer = _pendingInputs == null;
    _pendingInputs ??= 0;
    try {
      final previous = _stateBits;
      _stateSet(.disabled, value);
      if (value) {
        // 先关输入门，再由旧事件结清整条活动分支。解除禁用必须等待新的输入。
        _stateSet(.hovered, false);
        _stateSet(.pressed, false);
        _hoverEntryBounds = null;
      }
      _statesChanged(previous);
      // 表面禁用时需要重新命中，即使没有样式变化。
      markNeedsPaint();
      if (value) EventEngin.cancelSubtree(this);
    } finally {
      if (outer) _flushInputs();
    }
  }

  // --- 两种模式共用的帧提交 --------------------------------------------------

  bool _isDisposing = false;

  /// 完整级联已稳定化等值变量，纯继承也已判等。只复用同一旧表的结论，重入换表后重新检查。
  InheritedDelta? _commitResolved(
    ResolvedStyle value,
    FieldMask? knownChanges, {
    FieldMask themeAnimationMask = FieldMask.empty,
    Map<Object, Object>? checkedVars,
    bool inWalk = false,
    bool instantTheme = false,
  }) {
    final changedMask =
        knownChanges ??
        CascadeTick.diff(
          _committed,
          value,
          hasConsumers: firstChild != null || _content != null || (_styleChildren?.isNotEmpty ?? false),
        );
    if (instantTheme) themeAnimationMask = changedMask;
    assert(BenchmarkProbe.trace(this, 'commit', themeAnimationMask));
    var varsChanged = false;
    var notifyBridge = false;
    final initial = _committed == null;
    final oldCommitted = _committedResolved;
    _committed = value;
    if (!identical(oldCommitted, value)) {
      if (!identical(oldCommitted.local, value.local)) _commitLocal(oldCommitted, value, initial);
      final oldInheritedBox = oldCommitted.inheritedBox;
      final oldVars = oldCommitted.vars;
      final newVars = value.vars;
      if (oldCommitted.box.opacity != null || value.box.opacity != null) _syncCompositedOpacity(oldCommitted, value);
      // cursor 只继承、不改变像素；静止鼠标仍需在下一帧读取新的样式光标。
      if (oldInheritedBox.cursor != value.inheritedBox.cursor ||
          oldInheritedBox.pointerEvents != value.inheritedBox.pointerEvents) {
        owner?.requestVisualUpdate();
      }
      notifyBridge =
          _pendingInputs == null && _cascadeBridgeChanges != null && oldCommitted.inheritedValuesDiffer(value);
      if (_textStyleBuildDeps != null &&
          (!identical(oldCommitted.textStyle, value.textStyle) ||
              oldCommitted.textOptions != value.textOptions ||
              oldCommitted.textDecorationLine != value.textDecorationLine ||
              oldCommitted.textBackgroundColor != value.textBackgroundColor)) {
        _textStyleBuildDeps?.notifyCommit({TextStyle: _buildTextStyle});
      }
      if (!identical(oldVars, newVars)) {
        if (identical(oldVars, checkedVars) || oldVars != newVars) {
          assert(++BenchmarkProbe.varHostChanges > 0);
          // 常规首挂先 attach 再装子树。Portal 另有逻辑子节点，子类也可能自管后代遍历。
          varsChanged = firstChild != null || (_styleChildren?.isNotEmpty ?? false) || runtimeType != RenderDiv;
        }
        assert(_varsBuildDeps == null || BenchmarkProbe.trace(this, 'vars', themeAnimationMask));
        _varsBuildDeps?.notifyCommit(newVars);
      }
      _content?.styleCommit(oldCommitted, value, changedMask);
      _listenToClipper(attached ? _committedResolved.box.clipPath : null);
    }
    // 首挂通常还没有内容或后代。局部监听器在上面独立同步，没有差异就不进字段路由。
    if (changedMask.isEmpty && !varsChanged && !notifyBridge) return null;
    if (changedMask.isNotEmpty) _markCompositingBitsIfBackdropChanged(changedMask);
    final delta = DamageRouter.route(
      host: this,
      changedMask: changedMask,
      inheritableHost: this,
      themeAnimationMask: themeAnimationMask,
      varsChanged: varsChanged,
      inWalk: inWalk,
    );
    // 外部回调可同步修改本节点或另一棵树；不要在回调返回后重新写入旧提交。
    if (notifyBridge) _cascadeBridgeChanges?._publish();
    return delta;
  }

  void _listenToClipper(CustomClipper<Path>? next) {
    if (identical(_listenedClipper, next)) return;
    _listenedClipper?.removeListener(_handleClipperReclip);
    _listenedClipper = next;
    _listenedClipper?.addListener(_handleClipperReclip);
  }

  void _handleClipperReclip() {
    markNeedsPaint();
    _cascadeBridgeChanges?._publishGeometry();
  }

  /// backdropFilter 会创建 `BackdropFilterLayer`、filter 会创建
  /// `ImageFilterLayer`，开关变化时需要刷新合成位。
  void _markCompositingBitsIfBackdropChanged(FieldMask changedMask) {
    if (FieldMask.has(changedMask, TransitionField.transform.index) ||
        FieldMask.has(changedMask, TransitionField.transformOrigin.index) ||
        FieldMask.has(changedMask, TransitionField.clipPath.index) ||
        FieldMask.has(changedMask, TransitionField.clipBehavior.index)) {
      _cascadeBridgeChanges?._publishGeometry();
    }
    if (FieldMask.has(changedMask, TransitionField.backdropFilter.index) ||
        FieldMask.has(changedMask, TransitionField.filter.index)) {
      markNeedsCompositingBitsUpdate();
    }
  }

  // --- InheritableNode -----------------------------------------------------

  @override
  ResolvedStyle get committedResolvedStyle {
    _checkAlive();
    return _committedResolved;
  }

  /// 不进入过渡的本地配置也由快照驱动，不能用过渡位图是否为空判断。
  void _commitLocal(ResolvedStyle previous, ResolvedStyle value, bool initial) {
    if (_pixelSnap != null && value.options?.pixelSnap != true) _setPixelSnap(null);
    if (!initial &&
        ((previous.options?.pixelSnap == true) != (value.options?.pixelSnap == true) ||
            (previous.options?.snapDecoration == true) != (value.options?.snapDecoration == true) ||
            (previous.options?.isAntiAlias == false) != (value.options?.isAntiAlias == false) ||
            (previous.options?.physicalPixels == true) != (value.options?.physicalPixels == true))) {
      markNeedsPaint();
    }
    if (attached && (!initial || firstChild != null) && previous.userSelect != value.userSelect) {
      reattachSelectionParticipantsInSubtree(this);
    }
    if (previous.selectionBackgroundColor != value.selectionBackgroundColor ||
        previous.selectionColor != value.selectionColor) {
      _selectionBuildDeps?.notifyCommit({OnSelectionPaint: (value.selectionBackgroundColor, value.selectionColor)});
      if (!initial || firstChild != null) _repaintSelectedDescendants();
    }
  }

  /// 样式声明变化时失效，传播全程只使用这一份显式字段位图。
  FieldMask? _explicitInheritedMaskCache;

  FieldMask get explicitlySetMask => _explicitInheritedMaskCache ??= StyleSpec.explicitInheritedMask(_style);

  @override
  void visitInheritableChildren(void Function(InheritableNode child) visitor) => _visitNearestDescendants(visitor);

  /// 一次接收父级本帧的所有变化。遮挡只剪掉计算，不能丢掉最新父快照。
  @internal
  @override
  InheritedDelta? reresolveFromInheritance(InheritedDelta change) {
    if (_fixed || !attached || _isDisposing || !_styleAttached) return null;
    _parentResolved = change.source.committedResolvedStyle;
    assert(!change.vars || ++BenchmarkProbe.varHostVisits > 0);
    final fields = change.fields.isEmpty ? FieldMask.empty : FieldMask.andNot(change.fields, explicitlySetMask);
    if (fields.isNotEmpty || (change.vars && StyleVariants.hasVariantVarsOf(_style))) {
      var theme = change.theme;
      if (theme.isNotEmpty) {
        theme = .andNot(.and(theme, fields), StyleSpec.activeVariantDeclaredMask(_style, _stateBits));
      }
      return _reresolve(inheritedThemeAnimationMask: theme, inWalk: true);
    }
    if (!change.vars) return null;
    // 只有变量且声明不含变体变量时，无须重跑级联，也不改变动画目标。
    final parent = _parentResolved;
    final parentVars = parent == null ? InheritedVars.empty : InheritedVars.of(parent.vars);
    final newVars = parentVars.merge(_style?.vars);
    final oldVars = _committedResolved.vars;
    if (identical(newVars, oldVars) || newVars == oldVars) return null;
    final target = _targetResolved;
    final committed = _committedResolved;
    final next = committed.copyWith(vars: newVars);
    _targetResolved = identical(target, committed) ? next : target.copyWith(vars: newVars);
    return _commitResolved(next, .empty, checkedVars: oldVars, inWalk: true);
  }

  // --- Single child --------------------------------------------------------

  /// 插入由宿主管理的子树。[RenderDiv.resolved] 只能接收一个 RenderBox，不能和自绘内容并存。
  @override
  void insert(RenderBox child, {RenderBox? after}) {
    _checkAlive();
    if (_fixed && (_content != null || firstChild != null)) {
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
    if (firstChild != null || runtimeType != RenderDiv) _markSubtreeNeedsLayoutForReference();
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
    _debugLayoutCount++;
    assert(++BenchmarkProbe.performLayoutCount > 0);
    markHitBoundsDirty();
    if (firstChild == null &&
        _paddingConsumer == null &&
        _pendingAutoLengthSnapshotMask.isEmpty &&
        runtimeType == RenderDiv &&
        _layoutSimpleLeaf()) {
      return;
    }
    _syncConsumedPadding();
    final metrics = _prepareLayout(_committedResolved, constraints);
    if (_pendingAutoLengthSnapshotMask.isNotEmpty) _resolvePendingAutoLengthSnapshots(metrics);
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
    if (_content?.clipsHitBounds ?? false) return true;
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

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    _content?.beginHitTest();
    // 拖拽指针锁：整树吞命中 + 锁光标（见 [DragPointerLock] 类注）；进行
    // 中的拖拽走 down 捕获路由投递，不经过本分支。
    if (DragPointerLock.isActive) {
      result.add(HitTestEntry(dragPointerLockBarrier));
      return true;
    }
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
    if (hitTarget || inside && !_pointerEventsNone && event?.behavior == HitTestBehavior.translucent) {
      result.add(BoxHitTestEntry(this, transformed));
      if (_eventDispatcher != null || _host?.acceptsPointerFocus == true) InputPath.record(result);
    }
    return hitTarget;
  }

  /// 本节点解析后的 `pointer-events` 是否为 [PointerEvents.none]。
  ///
  /// 继承值经 cascade 落进 committed（未声明跟随最近 Div 祖先），hitTest 期
  /// 实时读取——无需任何 damage 通道，变化帧结束后 MouseTracker 重命中即生效。
  bool get _pointerEventsNone => _committedResolved.inheritedBox.pointerEvents == PointerEvents.none;

  /// 子树命中入口（禁用与 `pointer-events` 闸门）。
  bool _hitTestChildrenGated(BoxHitTestResult result, Offset position) {
    // 禁用表面不命中内容，避免文本 / 独立子控件抢光标或继续认领指针。
    if (disabled) return false;
    if (!_pointerEventsNone) return hitTestChildren(result, position: position);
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

  @override
  bool hitTestSelf(Offset position) {
    if (!_containsForHitTest(position)) return false;
    // pointer-events: none —— 自身（背景 / 事件 / 焦点点击入口）对指针透明。
    if (_pointerEventsNone) return false;
    // 禁用按钮会移除事件配置，仍须保留整个表面的命中以免点击穿透。
    if (disabled) return true;
    // 显式命中行为优先；纯交互样式宿主仍按默认不透明行为参与命中。
    if (_eventDispatcher != null) return (event?.behavior ?? HitTestBehavior.opaque) == HitTestBehavior.opaque;
    // 纯悬停宿主不创建 dispatcher，命中口径与其他交互样式保持一致。
    if (_tracksHover) return true;
    // 有焦点入口时，即使没有事件或视觉内容，也应允许点击聚焦。
    if (_host?.acceptsPointerFocus ?? false) return true;
    // 有视觉内容：bgColor 参与命中
    if (_committedResolved.box.bgColor != null) return true;
    return false;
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
    final hoverEntryBounds = _hoverEntryBounds;
    return hoverEntryBounds != null &&
        _stateHas(.hovered) &&
        SchedulerBinding.instance.schedulerPhase == SchedulerPhase.postFrameCallbacks &&
        hoverEntryBounds.contains(position);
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
  EventEngin? get eventInput => _eventDispatcher;

  @override
  void focusOnDown(PointerDownEvent event) {
    final host = _host;
    if (!disabled && host != null && host.acceptsPointerFocus) {
      host.requestPointerFocus(event, _focusLocalPositionForPointer());
    }
  }

  // --- MouseTrackerAnnotation 接口 -----------------------------------------

  @override
  PointerEnterEventListener? get onEnter => _hasUserPointerEnter || _tracksHover ? _handlePointerBoundary : null;

  @override
  PointerExitEventListener? get onExit => _hasUserPointerExit || _tracksHover ? _handlePointerBoundary : null;

  @override
  MouseCursor get cursor {
    final cursor = disabled
        ? SystemMouseCursors.forbidden
        : _committedResolved.inheritedBox.cursor ?? event?.cursor ?? _content?.cursor ?? MouseCursor.defer;
    // 默认光标无需为滚动冻结逐层查找祖先。
    return !identical(cursor, MouseCursor.defer) && ScrollCursorFreeze.contains(this) ? MouseCursor.defer : cursor;
  }

  @override
  bool get validForMouseTracker {
    if (!attached) return false;
    // 仅判断是否订阅，不为判空取两次回调。自定义宿主仍尊重它覆写的边界入口。
    final boundary = runtimeType == RenderDiv
        ? _hasUserPointerEnter || _hasUserPointerExit || _tracksHover
        : onEnter != null || onExit != null;
    return boundary ||
        (disabled || _committedResolved.inheritedBox.cursor != null || event?.cursor != null) &&
            !ScrollCursorFreeze.contains(this);
  }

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
      // 语义可能晚于焦点变化生成，持有焦点集成时直接回读节点的当前值。
      focusedForSemantics: _host?.hasPrimaryFocus ?? _focusedForSemantics,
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

  // --- Lifecycle -----------------------------------------------------------

  @override
  void attach(PipelineOwner owner) {
    _checkAlive();
    super.attach(owner);
    if (_fixed) {
      _listenToClipper(_committedResolved.box.clipPath);
      _content?.attach();
      return;
    }
    final source = _bindStyleParent();
    // ContainerRenderObjectMixin.attach 先递归挂载预装子树。此时父级虽有 owner，
    // 但还没提交新快照；等它完成后从上到下接线，不拿旧值跑一遍再纠正。
    if (source is RenderDiv && source._waitingForStyle) return;
    _attachStyle(source);
  }

  @override
  void detach() {
    _configurationRevision++;
    _styleParent?._styleChildren?.remove(this);
    _eventDispatcher?.detach();
    super.detach();
    _parentResolved = null;
    _content?.detach();
    _animDriver?.cancelAll();
    _pendingAutoLengthSnapshotMask = FieldMask.empty;
    // keyframe 时钟清零（CSS 元素移出文档口径：重挂载后从头播）。
    _keyframeRunner?.reset();
    _attachedAsStyleRoot = null;
    _listenToClipper(null);
    // 旧视图的图层和图片监听不能跨挂载保留；重新绘制时按需恢复。
    _paintControllerOrNull?.dispose();
  }

  @override
  void dispose() {
    _isDisposing = true;
    _disposeBindings();
    _listenToClipper(null);
    _content?.dispose();
    _content = null;
    _paintControllerOrNull?.dispose();
    _paintControllerOrNull = null;
    _directPaintFor = null;
    _style = null;
    _semantics = null;
    _committed = null;
    _targetResolved = ResolvedStyle.initial;
    super.dispose();
  }
}
