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
import '../../../foundation/focus/reason.dart';
import '../../../styles/style/dimension.dart';
import '../../../styles/style/resolved.dart';
import '../../../styles/style/style.dart';
import '../../selection/core/core.dart'
    show OnSelectionPaint, reattachSelectionParticipantsInSubtree, selectionParticipantOf;
import '../event/pointer/path.dart';
import '../event/drag_pointer_lock.dart';
import '../../../events/event.dart';
import '../event/engin.dart';
import '../semantics/frame.dart';
import '../semantics/render_semantics.dart';
import '../semantics/semantics.dart';
import '../style/animation/driver.dart';
import '../style/animation/field_animation.dart';
import '../style/animation/keyframe_runner.dart';
import '../../style/spec.dart';
import '../style/cascade/tick.dart';
import '../style/damage.dart';
import '../style/inheritance/inheritable_node.dart';
import '../../../foundation/benchmark_probe.dart';
import '../../style/bit_mask.dart';
import '../style/internal/content.dart';
import '../../style/field_spec.dart';
import '../../style/inherited_vars.dart';
import '../style/state/state.dart';
import '../style/state/vars_dependents.dart';
import '../../style/theme_mode.dart' show ThemeModeData;
import 'box_painter.dart';
import 'element_host.dart';
import 'hit_bounds.dart';
import 'scroll_cursor_freeze.dart';

part '_intrinsics.dart';
part 'box_insets.dart';
part 'layout_reference.dart';
part 'paint_controller.dart';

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

class _DivParentData extends ContainerBoxParentData<RenderBox> {}

/// Div 的盒布局和绘制。使用 [RenderDiv.resolved] 独立渲染，或使用 [RenderDiv.new] 组合声明与事件。
class RenderDiv extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        RenderBoxContainerDefaultsMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        _LayoutReferenceBox,
        OverflowHitBounds
    implements InheritableNode, MouseTrackerAnnotation, EventHost, EventFocusHost, EventInputHost {
  /// 创建供**自定义 RenderObject 宿主**直接持有的节点（render 层正门）。
  RenderDiv({Style? style, Event? event, this._semantics, Object? child, bool disabled = false, bool selected = false})
    : _fixed = false {
    _style = style;
    // 构造期写入调用方控制的状态，首次级联就能命中对应变体。
    if (disabled) _stateSet(DivState.disabled, true);
    if (selected) _stateSet(DivState.selected, true);
    if (event != null) {
      _ensureEventDispatcher().event = event;
    } else if (_style != null) {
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

  // 级联快照与副作用由宿主持有，避免每个节点分配只作转发的 Engine/Host。
  // 动画、文本和绘制资源分别按需创建，不增加常规空盒的实例负担。

  Style? _style;

  // null 只表示还未提交过。即便首次提交的是 initial，后续变化也必须正常标脏。
  ResolvedStyle? _committed;
  ResolvedStyle get _committedResolved => _committed ?? ResolvedStyle.initial;

  ResolvedStyle _targetResolved = ResolvedStyle.initial;

  ResolvedStyle? _parentResolved;

  RenderDiv? _styleParent;
  Set<RenderDiv>? _styleChildren;

  /// 绑定逻辑样式祖先；仅跨渲染树的节点登记额外继承关系。
  @internal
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
    final physical = _findAncestor<InheritableNode>();
    if (source == null || source._isDisposing) {
      _styleParent = null;
      return physical;
    }
    if (!identical(source, physical)) (source._styleChildren ??= {}).add(this);
    return source;
  }

  /// 声明模式是否已经接到本次挂载的父快照。物理 attach 递归中，两者不一定同步。
  bool _styleAttached = false;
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

  /// 绑定所属 Element，创建渲染对象时调用一次。
  @internal
  void bindElementHost(RenderElementHost host) {
    _checkComposed();
    _host = host;
  }

  /// 获取当前节点实际持有的焦点。菜单可据此恢复焦点，无需访问内部事件宿主。
  FocusNode? get eventFocusNode => _host?.eventFocus?.node;

  @internal
  @override
  EventFocusTarget? get eventFocus => _host?.eventFocus;

  StyleAnimationDriver? _animDriver;
  // 仅动画节点懒订阅时钟环境，普通盒子不增加继承依赖。
  ValueListenable<TickerModeData>? _tickerModeNotifier;
  bool _tickerModeActive = true;

  /// 换父后重新寻找环境，摘树期间立即静音现有时钟。
  @internal
  void refreshTickerMode({bool active = true}) {
    _checkComposed();
    _tickerModeActive = active;
    _syncTickerSource();
  }

  TickerModeData get _effectiveTickerMode => _tickerModeActive
      ? (_tickerModeNotifier?.value ?? TickerModeData.fallback)
      : const TickerModeData(enabled: false, forceFrames: false);

  /// 两条时间线共用一份订阅。时钟开始前取得当前模式，最后一个停表后立即解绑。
  void _syncTickerSource() {
    final running = (_animDriver?.ticking ?? false) || (_keyframeRunner?.ticking ?? false);
    final source = _tickerModeActive && attached && running ? _host?.tickerModeNotifier : null;
    if (!identical(source, _tickerModeNotifier)) {
      _tickerModeNotifier?.removeListener(_updateTickerMode);
      _tickerModeNotifier = source;
      source?.addListener(_updateTickerMode);
    }
    _updateTickerMode();
  }

  void _updateTickerMode() {
    final value = _effectiveTickerMode;
    _animDriver?.tickerMode = value;
    _keyframeRunner?.tickerMode = value;
  }

  /// `to:auto` 必须等新 child 与父约束进入真实 layout 后再测量；这里只记待测轴。
  FieldMask _pendingAutoLengthSnapshotMask = FieldMask.empty;

  /// driver 懒化 ensure：只在真正要启动过渡时才付这次分配。
  StyleAnimationDriver _ensureAnimDriver() {
    final existing = _animDriver;
    if (existing != null) return existing;
    assert(() {
      BenchmarkProbe.animDriverInstantiateCount++;
      return true;
    }());
    return _animDriver = StyleAnimationDriver(
      onTick: _onAnimTick,
      lengthSnapshotResolver: _resolveLengthSnapshot,
      onActivity: _syncTickerSource,
    );
  }

  /// 只读查询空守卫：driver 未 alloc = 从未启动过动画 = 无活跃动画。
  bool get _hasActiveAnimations => _animDriver?.hasActiveAnimations ?? false;

  /// keyframe 动画运行时（CSS animations 通道，与 transition driver 并列）。
  /// 懒建：仅声明过 `Style.animation` 的节点付这次分配。
  KeyframeRunner? _keyframeRunner;

  /// 在提交前取得当前帧或被摘除字段的恢复值。延迟期没有填充时使用基础样式。
  Map<TransitionField, Object?>? _syncKeyframes(ResolvedStyle target) {
    var runner = _keyframeRunner;
    if (runner == null && !StyleVariants.mayDeclareAnimationsOf(_style)) return null;
    final anims = CascadeTick.effectiveAnimations(style: _style, state: _stateBits);
    if (runner == null) {
      if (anims.isEmpty || anims.every((animation) => animation.keyframes.isEmpty)) return null;
      runner = _keyframeRunner = KeyframeRunner(onTick: _onKeyframeTick, onActivity: _syncTickerSource);
    }
    runner.sync(anims);
    final values = runner.sample(target);
    if (!runner.hasClocks) {
      runner.dispose();
      _keyframeRunner = null;
    }
    return values.isEmpty ? null : values;
  }

  /// 时间推进只采样，不重新解析声明。
  void _onKeyframeTick() {
    final runner = _keyframeRunner;
    if (runner == null || _isDisposing || !attached) return;
    final values = runner.sample(_targetResolved);
    if (values.isEmpty) return;
    if (_hasActiveAnimations) {
      for (final field in values.keys) {
        _animDriver!.cancelAnimation(field);
      }
    }
    final (next, changedMask) = CascadeTick.writeFieldsFromAnimation(
      oldCommitted: _committedResolved,
      fieldValues: values,
    );
    if (changedMask.isNotEmpty) _commitResolved(next, changedMask);
  }

  // DamageRouter 为静态入口，无每节点实例。

  @override
  bool debugValidateChild(RenderObject child) => child is RenderBox;

  /// paint 编排协作体（backgroundImage 生命周期 + backdrop layer + paint 编排）。
  _PaintController? _paintControllerOrNull;

  _PaintController get _paintController => _paintControllerOrNull ??= _PaintController(this);

  /// 仅更新盒装饰的单位换算，不触发样式级联或布局。
  @internal
  void syncDecorationPixelRatio(double? ratio) {
    _checkComposed();
    final scale = ratio == null ? null : 1 / ratio;
    if (_paintControllerOrNull?._physicalPixel == scale) return;
    _paintController._physicalPixel = scale;
    markNeedsPaint();
  }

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

  /// 事件分发器。仅当 [event] 非 null 或 [style] 含交互状态变体时 lazy 构造
  /// （零开销 fast path）。
  EventEngin? _eventDispatcher;
  Rect? _hoverEntryBounds;

  bool _includeFocusSemantics = false;
  bool _focusableForSemantics = false;
  bool _focusedForSemantics = false;
  Semantics? _semantics;

  int _debugLayoutCount = 0;

  // --- 公开 API ------------------------------------------------------------

  /// 更新 Widget 的声明，在受控状态或环境状态变化时以完整配置计算过渡终点。
  ///
  /// [environmentStates] 是 Element 按样式变体从主题与断点作用域读取的状态位；[themeSwitch] 非空
  /// 表示所在主题作用域正在切换明暗，本帧的样式变化统一使用它的过渡参数。
  @internal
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

  /// 收齐输入后才提交，先更新画面值再发布状态。重入写入只合并到下一次，而不递归通知。
  void _flushInputs() {
    try {
      while (_pendingInputs != 0 && !_isDisposing) {
        final resolve = _pendingInputs == _resolveInput;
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
    if (_pendingInputs != _resolveInput) _pendingInputs = resolve ? _resolveInput : _notifyInput;
    if (outer) _flushInputs();
  }

  /// 事实位和样式需求分开。仅有状态读者时通知读者即可，不重新求值。
  void _statesChanged(int previous) {
    final changed = previous ^ _stateBits;
    if (changed != 0) _requestInput(resolve: StyleVariants.variantStatesMaskOf(_style) & changed != 0);
  }

  /// 查找最近的指定祖先，环境继承与依赖通知共用同一条父链遍历。
  T? _findAncestor<T>() {
    var p = parent;
    while (p != null) {
      if (p is T) return p as T;
      p = p.parent;
    }
    return null;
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

  /// 首次订阅时创建状态源并同步当前状态位；
  /// 构造函数期做的三件事）。挂 hook 必须在 add/removeListener 之前——hook 就
  /// 是 add/remove 到"从无到有 / 从有到无"临界点触发；不挂就漏 dispatcher 联动。
  DivStateSource _ensureStateSource() {
    _checkComposed();
    final existing = _stateSource;
    if (existing != null) return existing;
    assert(() {
      BenchmarkProbe.stateSourceInstantiateCount++;
      return true;
    }());
    final source = DivStateSource();
    source.onListenerPresenceChanged = _syncInterest;
    source.updateNodeStateBits(_stateBits);
    _stateSource = source;
    return source;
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

  /// lazy 构造 dispatcher 并把 pointer 状态桥到样式状态。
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
    _markPaintForDispatcherPresenceChange();
    return d;
  }

  /// dispatcher 从无到有 / 从有到无的临界点重绘一帧：[validForMouseTracker] /
  /// [cursor] 判据随 dispatcher 存废翻转，MouseTracker 只在帧后重估指针状态，
  /// 需要一次 markNeedsPaint 调度（对齐 RenderMouseRegion 口径）。事件配置
  /// 本身不影响 layer 结构，不做合成位失效。
  void _markPaintForDispatcherPresenceChange() {
    markNeedsPaint();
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

  /// 从 Element 层转发聚焦节点收到的键盘事件。
  KeyEventDetails? dispatchKeyEvent(KeyEvent event) => _ensureEventDispatcher().notifyKeyEvent(event);

  /// Element 层请求点击聚焦前写入本次 pointer 全局坐标。
  void rememberFocusEventPosition(Offset globalPosition, Offset localPosition) {
    _ensureEventDispatcher().rememberFocusPosition(globalPosition, localPosition);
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
    if (_needsDispatcherForVariants()) {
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
  bool _needsDispatcherForVariants() {
    if (_hasTapStateListener) return true;
    return (StyleVariants.variantStatesMaskOf(_style) & _dispatcherStateGate) != 0;
  }

  void _disposeEventDispatcher() {
    _eventDispatcher!.dispose();
    _eventDispatcher = null;
    _markPaintForDispatcherPresenceChange();
  }

  // 原始指针和拖动订阅不隐式启动触摸反馈计时器或重新解析样式。
  bool get _needsPressFeedback =>
      _hasTapStateListener || (StyleVariants.variantStatesMaskOf(_style) & (1 << DivState.pressed.index)) != 0;

  bool get _hasTapStateListener => _stateSource?.hasListenerFor(DivState.pressed) ?? false;

  // --- 状态变体 setter -----------------------------------------------------

  /// 设置 hover 状态。
  void setHover(bool v) => _setVisualState(DivState.hovered, v);

  /// 设置 tap 按压状态。
  void setTap(bool v) => _setVisualState(DivState.pressed, v);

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

  /// 设置自身明暗状态，供直接持有节点的宿主使用；[Div] 由主题作用域驱动。
  void setDark(bool v) {
    final dark = 1 << DivState.dark.index;
    syncEnvironmentStates((_stateBits & StyleVariants.environmentMask & ~dark) | (v ? dark : 0));
  }

  /// 写入从主题与断点作用域读取的状态位，只有声明了对应变体才重新级联。
  ///
  /// 挂载前只记录状态位，首次级联在 attach 时完成。
  @internal
  void syncEnvironmentStates(int states) {
    _checkComposed();
    assert((states & ~StyleVariants.environmentMask) == 0);
    final changed = (_stateBits & StyleVariants.environmentMask) ^ states;
    if (changed == 0) return;
    final previous = _stateBits;
    _stateBits ^= changed;
    if (attached) _statesChanged(previous);
  }

  // 同帧 Widget 重建也使用主题过渡，帧末清理。
  void _markThemeTransition(ThemeModeData value) {
    if (!_styleAttached) return;
    _pendingThemeTransition = value;
    if (_pendingThemeClearScheduled) return;
    _pendingThemeClearScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pendingThemeClearScheduled = false;
      _pendingThemeTransition = null;
    });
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
  bool get disabled => _stateHas(DivState.disabled);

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

  // --- Cascade tick --------------------------------------------------------

  bool _isDisposing = false;

  InheritedDelta? _reresolve({
    FieldMask inheritedThemeAnimationMask = FieldMask.empty,
    bool inWalk = false,
    bool mounting = false,
  }) {
    if (_isDisposing) return null;
    // 零时长主题切换不新建动画驱动，已有驱动仍参与本轮级联以处理在途动画。
    final theme = _pendingThemeTransition;
    final needsDriver =
        !mounting &&
        (_hasActiveAnimations ||
            (theme == null ? StyleVariants.mayDeclareTransitionsOf(_style) : theme.duration != Duration.zero));
    final previous = _committedResolved;
    assert(BenchmarkProbe.trace(this, 'resolve', inheritedThemeAnimationMask));
    final target = StyleSpec.resolve(
      style: _style,
      parent: _parentResolved,
      state: _stateBits,
      previousVars: previous.inheritedVars,
    );
    _targetResolved = target;
    final keyframes = _syncKeyframes(target);
    final frame = keyframes == null
        ? target
        : CascadeTick.writeFieldsFromAnimation(oldCommitted: target, fieldValues: keyframes).$1;
    final sample = needsDriver
        ? CascadeTick.tick(
            newTarget: frame,
            oldCommitted: previous,
            style: _style,
            state: _stateBits,
            driver: _animDriver,
            createDriver: _animDriver == null ? _ensureAnimDriver : null,
            forceTransitionDuration: theme?.duration,
            forceTransitionCurve: theme?.curve,
            inheritedThemeAnimationMask: inheritedThemeAnimationMask,
            keyframeAnimationMask: keyframes == null ? .empty : FieldSpecs.maskOf(keyframes.keys),
          )
        : null;
    // 瞬时切换没有后续动画帧，直接把本帧变化作为主题终值传下去，避免子节点再启动自己的过渡。
    return _commitResolved(
      sample?.newCommitted ?? frame,
      sample?.changedMask,
      checkedVars: previous.inheritedVars,
      inWalk: inWalk,
      instantTheme: theme?.duration == Duration.zero,
      themeAnimationMask: inheritedThemeAnimationMask,
    );
  }

  void _onAnimTick() {
    if (_isDisposing || !attached) return;
    final driver = _animDriver!;
    final fieldValues = <TransitionField, Object?>{};
    var themeAnimationMask = FieldMask.empty;
    for (final field in driver.activeFields) {
      final anim = driver.animationOf(field);
      if (anim == null) continue;
      fieldValues[field] = anim.currentValue();
      if (anim.isThemeMode) {
        themeAnimationMask = FieldMask.setBit(themeAnimationMask, field.index);
      }
    }
    if (fieldValues.isEmpty) return;
    final (next, changedMask) = CascadeTick.writeFieldsFromAnimation(
      oldCommitted: _committedResolved,
      fieldValues: fieldValues,
    );
    if (changedMask.isEmpty) return;
    _commitResolved(next, changedMask, themeAnimationMask: themeAnimationMask);
  }

  /// 完整级联已稳定化等值变量，纯继承也已判等。只复用同一旧表的结论，重入换表后重新检查。
  InheritedDelta? _commitResolved(
    ResolvedStyle value,
    FieldMask? knownChanges, {
    FieldMask themeAnimationMask = FieldMask.empty,
    InheritedVars? checkedVars,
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
      final oldVars = oldCommitted.inheritedVars;
      _syncCompositedOpacity(oldCommitted, value);
      // cursor 只继承、不改变像素；静止鼠标仍需在下一帧读取新的样式光标。
      if (oldInheritedBox.cursor != value.inheritedBox.cursor ||
          oldInheritedBox.pointerEvents != value.inheritedBox.pointerEvents) {
        owner?.requestVisualUpdate();
      }
      notifyBridge =
          _pendingInputs == null && _cascadeBridgeChanges != null && oldCommitted.inheritedValuesDiffer(value);
      if (!identical(oldCommitted.textStyle, value.textStyle) ||
          oldCommitted.textOptions != value.textOptions ||
          oldCommitted.textDecorationLine != value.textDecorationLine ||
          oldCommitted.textBackgroundColor != value.textBackgroundColor) {
        _notifyTextStyleBuildDependents();
      }
      if (!identical(oldVars, value.inheritedVars)) {
        if (identical(oldVars, checkedVars) || oldVars != value.inheritedVars) {
          assert(++BenchmarkProbe.varHostChanges > 0);
          // 常规首挂先 attach 再装子树。Portal 另有逻辑子节点，子类也可能自管后代遍历。
          varsChanged = firstChild != null || (_styleChildren?.isNotEmpty ?? false) || runtimeType != RenderDiv;
        }
        assert(_varsBuildDeps == null || BenchmarkProbe.trace(this, 'vars', themeAnimationMask));
        _varsBuildDeps?.notifyCommit(value.inheritedVars.map);
      }
      _content?.styleCommit(oldCommitted, value, changedMask);
      _listenToClipper(attached ? _committedResolved.box.clipPath : null);
    }
    _markCompositingBitsIfBackdropChanged(changedMask);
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
    _publishVisualGeometryChanged();
  }

  /// backdropFilter 会创建 `BackdropFilterLayer`、filter 会创建
  /// `ImageFilterLayer`，开关变化时需要刷新合成位。
  void _markCompositingBitsIfBackdropChanged(FieldMask changedMask) {
    if (FieldMask.has(changedMask, TransitionField.transform.index) ||
        FieldMask.has(changedMask, TransitionField.transformOrigin.index) ||
        FieldMask.has(changedMask, TransitionField.clipPath.index) ||
        FieldMask.has(changedMask, TransitionField.clipBehavior.index)) {
      _publishVisualGeometryChanged();
    }
    if (FieldMask.has(changedMask, TransitionField.backdropFilter.index) ||
        FieldMask.has(changedMask, TransitionField.filter.index)) {
      markNeedsCompositingBitsUpdate();
    }
  }

  void _publishVisualGeometryChanged() => _cascadeBridgeChanges?._publishGeometry();

  // --- InheritableNode -----------------------------------------------------

  @override
  ResolvedStyle get committedResolvedStyle {
    _checkAlive();
    return _committedResolved;
  }

  TextStyle get _buildTextStyle => _committedResolved.effectiveTextStyle();

  void _notifyTextStyleBuildDependents() {
    final dependencies = _textStyleBuildDeps;
    if (dependencies != null) dependencies.notifyCommit({TextStyle: _buildTextStyle});
  }

  /// 不进入过渡的本地配置也由快照驱动，不能用过渡位图是否为空判断。
  void _commitLocal(ResolvedStyle previous, ResolvedStyle value, bool initial) {
    if (_pixelSnap != null && value.options?.pixelSnap != true) _setPixelSnap(null);
    if (!initial &&
        ((previous.options?.pixelSnap == true) != (value.options?.pixelSnap == true) ||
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

  void _repaintSelectedDescendants() {
    final participant = selectionParticipantOf(this);
    if (participant != null && participant.currentSelectionRange != null) participant.markNeedsPaint();
    _visitNearestDescendants<RenderDiv>((child) => child._repaintSelectedDescendants());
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
    final parentVars = _parentResolved?.inheritedVars ?? InheritedVars.empty;
    final newVars = parentVars.merge(_style?.vars);
    final oldVars = _committedResolved.inheritedVars;
    if (identical(newVars, oldVars) || newVars == oldVars) return null;
    final target = _targetResolved;
    final committed = _committedResolved;
    final next = committed.copyWith(inheritedVars: newVars);
    _targetResolved = identical(target, committed) ? next : target.copyWith(inheritedVars: newVars);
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

  /// 将 width / height 的 auto 端点冻结为真实 used-size，供 transition 连续插值。
  double? _resolveLengthSnapshot(TransitionField field, bool fromAuto) {
    if (!attached) return null;
    if (fromAuto) {
      if (!hasSize) return null;
      return field == .width ? _boxSize.width : _boxSize.height;
    }
    // explicit → auto 的终点依赖更新后的 child、目标样式与父约束。style setter
    // 发生在 child update 之前，此处只登记；同帧真实 layout 会一次性测出终点。
    _pendingAutoLengthSnapshotMask = FieldMask.setBit(_pendingAutoLengthSnapshotMask, field.index);
    markNeedsLayout();
    return null;
  }

  /// 在真实 layout 中用最终 target 样式和已更新 child 补齐 `to:auto` 快照。
  void _resolvePendingAutoLengthSnapshots(_BoxLayout committed) {
    final pending = _pendingAutoLengthSnapshotMask;
    if (pending.isEmpty) return;
    _pendingAutoLengthSnapshotMask = FieldMask.empty;

    final driver = _animDriver;
    if (driver == null) return;
    final widthAnimation = FieldMask.has(pending, TransitionField.width.index)
        ? driver.animationOf(TransitionField.width)
        : null;
    final heightAnimation = FieldMask.has(pending, TransitionField.height.index)
        ? driver.animationOf(TransitionField.height)
        : null;
    final needsWidth = widthAnimation != null && widthAnimation.to == null && _targetResolved.box.width == null;
    final needsHeight = heightAnimation != null && heightAnimation.to == null && _targetResolved.box.height == null;
    if (!needsWidth && !needsHeight) return;

    // 两轴同时 auto 只做一次真实子树测量；随后正式 layout 会按动画当前值再排
    // 一次，故目标测量产生的 child offset/size 不会泄漏到本帧输出。
    final autoSize = _layoutBoxSizeForResolved(_targetResolved, committed);
    // 子树布局可同步更换目标或销毁节点。只允许将结果写回开始测量的那一代。
    if (_isDisposing || !attached) return;
    if (needsWidth && identical(driver.animationOf(.width), widthAnimation)) {
      widthAnimation.replaceNullLerpEndpoint(.pixels(autoSize.width));
    }
    if (needsHeight && identical(driver.animationOf(.height), heightAnimation)) {
      heightAnimation.replaceNullLerpEndpoint(.pixels(autoSize.height));
    }
  }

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

  /// 没有内容、盒距或比例约束的叶子，只有父约束和像素尺寸参与取值。
  /// 不为它创建子约束和中间几何；dry layout 仍走完整路径，便于对照。
  bool _layoutSizedLeaf() {
    final box = _committedResolved.box;
    final w = box.width, h = box.height;
    if (box.margin != null ||
        box.padding != null ||
        box.widthFactor != null ||
        box.heightFactor != null ||
        box.aspectRatio != null ||
        box.minWidth != null ||
        box.maxWidth != null ||
        box.minHeight != null ||
        box.maxHeight != null ||
        (w != null && (w.kind != .pixels || !w.pxPart.isFinite)) ||
        (h != null && (h.kind != .pixels || !h.pxPart.isFinite))) {
      return false;
    }

    final limits = constraints;
    final next = limits.constrainDimensions(w?.pxPart ?? 0, h?.pxPart ?? 0);
    if (_pixelSnap != null && (_boxOrigin != .zero || _boxSize != next)) _pixelSnap = null;
    _boxOrigin = _contentOrigin = .zero;
    _boxSize = next;
    // 以后可能插入依赖祖先尺寸的子树。宽松约束下的隐式零值不是百分比参照。
    _setLayoutReference(
      w != null || limits.hasTightWidth ? next.width : null,
      h != null || limits.hasTightHeight ? next.height : null,
    );
    size = next;
    return true;
  }

  @override
  void performLayout() {
    _debugLayoutCount++;
    assert(() {
      BenchmarkProbe.performLayoutCount++;
      return true;
    }());
    markHitBoundsDirty();
    _syncConsumedPadding();
    if (firstChild == null &&
        _content == null &&
        _paddingConsumer == null &&
        _pendingAutoLengthSnapshotMask.isEmpty &&
        runtimeType == RenderDiv &&
        _layoutSizedLeaf()) {
      return;
    }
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
  bool get _usesCompositedOpacity => _resolveOpacity(_committedResolved).layer < 255;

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
        origin & _paintBoxSize,
        _PaintController._fill(background, _committedResolved.options?.isAntiAlias != false),
      );
    }
    _paintContent(context, offset);
  }

  // 命中、裁剪和语义共用绘制边界。布局和变换中心仍使用原始尺寸。
  ({Offset shift, Size size})? _pixelSnap;
  Offset get _pixelShift => _pixelSnap?.shift ?? Offset.zero;
  Size get _paintBoxSize => _pixelSnap?.size ?? _boxSize;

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
        _stateHas(DivState.hovered) &&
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

  bool get _hasUserPointerEnter => _eventDispatcher?.event?.onPointerEnter != null;

  bool get _hasUserPointerExit => _eventDispatcher?.event?.onPointerExit != null;

  bool get _tracksHover =>
      (StyleVariants.variantStatesMaskOf(_style) & (1 << DivState.hovered.index)) != 0 ||
      (_stateSource?.hasListenerFor(DivState.hovered) ?? false);

  @override
  PointerEnterEventListener? get onEnter => _hasUserPointerEnter || _tracksHover ? _handlePointerBoundary : null;

  @override
  PointerExitEventListener? get onExit => _hasUserPointerExit || _tracksHover ? _handlePointerBoundary : null;

  void _handlePointerBoundary(PointerEvent event) {
    if (_isDisposing || disabled) return;
    if (event is PointerEnterEvent && _hasUserPointerEnter) {
      _eventDispatcher!.handlePointerEnter(event);
    } else if (event is PointerExitEvent && _hasUserPointerExit) {
      _eventDispatcher!.handlePointerExit(event);
    }
    if (!_isDisposing && _tracksHover) setHover(event is PointerEnterEvent);
  }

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

  /// 普通 Element 创建节点时还没有子树，不为这条路径创建队列或挂载监听器。
  void _attachStyle(InheritableNode? source) {
    final firstAttach = _committed == null;
    _eventDispatcher?.attach();
    _parentResolved = source?.committedResolvedStyle;
    // 首次提交的回调就可能同步改父级。可以接收新变化，但挂载本身不做过渡。
    _styleAttached = true;
    // 明暗与断点位已由 Element 在挂载前写入，首挂只级联一次；
    // 重挂时重建动画时钟并回落目标值，不能保留摘树前的过渡采样。
    _reresolve(mounting: true);
    _listenToClipper(_committedResolved.box.clipPath);
    _content?.attach();
    // 路由返回和 GlobalKey 换父会重挂保留节点，入场只属于节点首次出现。
    if (firstAttach) _maybeStartEnterTransitions();
    if (firstChild != null || (_styleChildren?.isNotEmpty ?? false)) {
      _visitNearestDescendants<RenderDiv>((child) {
        if (child._waitingForStyle) child._attachStyle(this);
      });
    }
  }

  /// `Style.starting`（CSS `@starting-style` 等价）：首次挂载帧以
  /// starting 声明值为起点、向 committed 基值启动 transition。
  ///
  /// 规则见 [Style.starting] 文档：仅 effective transitions 覆盖的非离散
  /// 字段生效；保留节点重挂不重播。
  void _maybeStartEnterTransitions() {
    final starting = _style?.starting;
    if (starting == null) return;
    final startingValues = StyleSpec.of(starting).declarations;
    if (startingValues.isEmpty) return;

    final state = _stateBits;
    Map<TransitionField, Object?>? pinValues;
    for (final (field, startValue) in startingValues) {
      final spec = FieldSpecs.of(field);
      if (spec.isDiscrete || (_keyframeRunner?.applies(field) ?? false)) continue;
      final transition = CascadeTick.firstCoveringTransition(style: _style, state: state, field: field);
      if (transition == null || (transition.duration == Duration.zero && transition.delay == Duration.zero)) {
        continue;
      }
      final targetValue = spec.read(_committedResolved);
      if (startValue == targetValue) continue;
      final animation = FieldAnimation(
        field: field,
        from: startValue,
        to: targetValue,
        duration: transition.duration,
        curve: transition.curve,
        delay: transition.delay,
      );
      _ensureAnimDriver().startAnimation(animation);
      (pinValues ??= <TransitionField, Object?>{})[field] = startValue;
    }
    if (pinValues == null) return;
    // 首帧钉在 starting 值（CSS：过渡进度 0 的视觉即起始样式）。
    final (next, changedMask) = CascadeTick.writeFieldsFromAnimation(
      oldCommitted: _committedResolved,
      fieldValues: pinValues,
    );
    if (changedMask.isEmpty) return;
    _commitResolved(next, changedMask);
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
    _styleAttached = false;
    _listenToClipper(null);
    // 旧视图的图层和图片监听不能跨挂载保留；重新绘制时按需恢复。
    _paintControllerOrNull?.dispose();
  }

  @override
  void dispose() {
    _isDisposing = true;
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

/// 仅供渲染测试显式导入。不要通过模块入口导出测试探针或可变的绘制控制器。
@visibleForTesting
extension RenderDivTestAccess on RenderDiv {
  /// 仅读取当前缓存的标识和计数，不触发控制器创建。
  ({
    Object? bgImagePainter,
    DecorationImage? bgImagePainterFor,
    Object? borderDashCacheForTest,
    int paintShapeClassifyCountForTest,
  })?
  get paintControllerForTest {
    final controller = _paintControllerOrNull;
    if (controller == null) return null;
    return (
      bgImagePainter: controller._bgImagePainter,
      bgImagePainterFor: controller._bgImagePainterFor,
      borderDashCacheForTest: controller._borderDash,
      paintShapeClassifyCountForTest: controller._paintShapeClassifyCount,
    );
  }

  /// 级联的目标样式，不是过渡过程中的采样值。
  ResolvedStyle get targetStyleForTest => _targetResolved;

  /// 当前有无正在运行的样式动画。
  bool get hasActiveAnimationsForTest => _hasActiveAnimations;

  /// 只读生命周期检查，不为测量创建资源或安装监听。
  ({int logicalChildren, bool ticker, bool ticking, bool measuring, bool clip, bool input, bool state})
  get resourcesForTest => (
    logicalChildren: _styleChildren?.length ?? 0,
    ticker: _tickerModeNotifier != null,
    ticking: (_animDriver?.ticking ?? false) || (_keyframeRunner?.ticking ?? false),
    measuring: _pendingAutoLengthSnapshotMask.isNotEmpty,
    clip: _listenedClipper != null,
    input: _eventDispatcher != null,
    state: _stateSource != null,
  );

  /// 普通半透明盒持有的合成层。
  OpacityLayer? get compositedOpacityLayerForTest {
    final layer = debugLayer;
    return layer is OpacityLayer ? layer : null;
  }
}

/// 连接视图渲染状态与组件实现，供主题桥等组件使用。
@internal
extension RenderDivStateAccess on RenderDiv {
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
    if (dispatcher == null || dispatcher.event != null || _needsDispatcherForVariants()) return;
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
  RenderDiv? get internalStyleParent => _fixed ? null : _styleParent ?? _findAncestor<RenderDiv>();

  /// 按键登记订阅，未定义的变量也要订阅，以便首次赋值后通知读者。
  Object? readVariableForBuild(Element reader, Object key, InheritedElement scope) {
    final vars = _committedResolved.inheritedVars.map;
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

  /// 首次订阅时才创建内部状态源。
  DivStateSource get stateSource => _ensureStateSource();
}
