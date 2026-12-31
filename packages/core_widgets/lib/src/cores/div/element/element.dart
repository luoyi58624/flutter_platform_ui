import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show ValueListenable, internal, protected, visibleForTesting;
import 'package:flutter/gestures.dart' show PointerEnterEvent, PointerExitEvent;
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter/rendering.dart'
    show BoxHitTestEntry, BoxHitTestResult, HitTestEntry, RenderErrorBox, PipelineOwner, SemanticsConfiguration;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show PointerEnterEventListener, PointerExitEventListener;

import '../../../../flutter_widgets.dart';

import '../../../events/event.dart' show Event;
import '../../../foundation/benchmark_probe.dart' show BenchmarkProbe;
import '../../../foundation/focus/focus.dart';
import '../../../styles/style/resolved.dart';
import '../../../styles/style/style.dart' show DivState, Style, StyleVariants, TransitionStyle, TransitionField;
import '../../selection/core/participant.dart' show OnSelectionPaint, selectionParticipantOf;
import '../div.dart' show Div, DivContentAccess;
import '../event/drag_pointer_lock.dart';
import '../event/engin.dart';
import '../event/pointer/path.dart';
import '../focus/keep_focus.dart' show KeepFocusScope;
import '../render/render.dart';
import '../render/scroll_cursor_freeze.dart';
import '../semantics/frame.dart';
import '../semantics/semantics.dart' show Semantics, declaresSiblingBlocking;
import '../style/engin/bit_mask.dart';
import '../style/engin/engin.dart';
import '../style/engin/field_spec.dart';
import '../style/engin/inherited_vars.dart';
import '../style/internal/animation/driver.dart';
import '../style/internal/animation/keyframe_runner.dart';
import '../style/internal/cascade/tick.dart';
import '../render/content.dart';
import '../style/internal/state/build_dependency_phase.dart';
import '../style/internal/state/build_lifetime.dart';
import '../style/internal/state/state.dart';
import '../style/internal/state/vars_dependents.dart';
import '../style/theme_mode.dart';
import '../text/engine.dart' show TextEngine, defaultTextAccessibility;
import '../icon/engine.dart' show IconEngine;

part '../focus/binding.dart';
part '../text/binding.dart';
part 'box.dart';
part 'content.dart';
part 'inheritance.dart';
part 'input.dart';
part 'style.dart';
part 'test_access.dart';
part 'timeline.dart';

/// 一个已挂载的 [Div]。从 `Div.of(context).element` 或自身 `GlobalKey.currentContext` 取得。
///
/// 直接读取节点不登记构建依赖。需要随变量、正文或状态变化重建时，
/// 在 build 中使用 `Div.of(context)` 的对应属性。不要跨卸载保存节点。
class DivElement extends RenderObjectElement {
  /// 由 [Div.createElement] 创建。应用通常直接访问树上的实例。
  DivElement(Div super.widget);

  /// 从命中对象取得对应节点。手工 RenderDiv、非 Div 目标和已释放的盒子返回 null。
  static DivElement? from(Object? target) => target is _DivBox ? target._element : null;

  /// 当前生效的视图声明，包含外部传入的 style、event 和受控状态。
  @override
  Div get widget => super.widget as Div;

  /// 读取尺寸、坐标和渲染几何。该盒子的帧写入由本节点负责。
  @override
  RenderDiv get renderObject => super.renderObject as RenderDiv;

  /// 当前帧，也是后代实际继承的快照，不是布局后的尺寸。
  ResolvedStyle get currentStyle => renderObject.committedResolvedStyle;

  /// 过渡、关键帧之前的级联目标。普通静态节点只保留一份快照。
  ResolvedStyle get targetStyle => _timeline?.target ?? currentStyle;

  /// 在样式帧改变后通知，适合自绘或编辑器。仅读取 [currentStyle] 不创建监听器。
  Listenable get styleChanges {
    _checkAlive();
    return _styleChanges ??= ValueNotifier(currentStyle);
  }

  /// 当前节点实际挂接的焦点；读取不会创建焦点。
  FocusNode? get focusNode => _focus?.node;

  /// 视图受控状态。禁用不会取消选中。
  bool get selected => _has(.selected);

  /// 是否阻止指针与焦点输入。
  bool get disabled => _has(.disabled);

  /// 已跟踪的指针是否位于盒内。读取本身不启动悬停跟踪。
  bool get hovered => _has(.hovered);

  /// 是否正在显示按压反馈，含键盘激活和视觉保持期。
  bool get pressed => _has(.pressed);

  /// 当前节点是否为主焦点。
  bool get focused => _has(.focused);

  /// 当前节点或后代是否拥有焦点。
  bool get focusWithin => _has(.focusWithin);

  /// 是否显示键盘焦点指示。
  bool get focusVisible => _has(.focusVisible);

  /// 订阅节点的交互状态变化。只在需要时接入悬停、按压等反馈。
  void addInteractionListener(VoidCallback listener) {
    stateSource.addListener(
      listener,
      states: const {.disabled, .selected, .pressed, .hovered, .focused, .focusVisible, .focusWithin},
    );
  }

  /// 可以晚于节点释放调用，退订不会创建状态源。
  void removeInteractionListener(VoidCallback listener) => _stateSource?.removeListener(listener);

  /// 派生内容可在构建阶段合并环境与声明，例如 Icon 的尺寸和方向。
  @protected
  Style? get widgetStyle => widget.style;

  /// 当前声明对应的事件。派生节点可补充键盘激活等默认行为。
  @protected
  Event? get widgetEvent => widget.event;

  /// 当前声明对应的读屏配置，首帧和后续更新共用此入口。
  @protected
  Semantics? get widgetSemantics => widget.semantics;

  /// 派生内容在顶层监听值解包后转换内容；普通标量的原地更新不经过这里。
  @protected
  Object? resolveContent(Object? child) => widget.resolveChild(child);

  // 声明、交互和样式关系；首帧直接传给 RenderDiv，并非每节点常驻一个引擎。
  Style? _style;
  int _stateBits = 0;
  DivElement? _styleParent;
  bool _localTheme = false;
  Object? _styleChildren; // 单子直接存节点，分支才升级为 Set。
  FieldMask? _explicitMask;
  _Timeline? _timeline;
  EventEngin? _input;

  // 有读者时才分配对应通道。
  Set<BuildDependencySource>? _subscriptions;
  DivStateSource? _stateSource;
  VarsBuildDependents? _varsBuildDeps;
  VarsBuildDependents? _textStyleBuildDeps;
  VarsBuildDependents? _selectionBuildDeps;
  ValueNotifier<ResolvedStyle>? _styleChanges;

  // null 空闲；批内写入合并。取消回调替换配置时旧批次必须停止。
  static const _notifyInput = 1, _resolveInput = 2;
  int? _pendingInputs;
  int _revision = 0;
  bool _disposed = false;

  Element? _child;
  // 普通 Widget 跨 Focus 层移动时保留子树，直接嵌套的 Div 不需要键。
  late final _contentKey = GlobalKey();
  ValueListenable<Object?>? _childListenable;
  bool _childNeedsUpdate = false;
  bool _updatingContent = false;

  /// 焦点集成：只有声明了焦点来源的视图才持有，见 [_FocusSources._syncFocus]。
  _DivFocus? _focus;
  // 只跨相邻的 Div 转交焦点挂点，遇到普通 Widget 则由 Flutter 的 Focus 接管。
  FocusNode? _parentFocus;

  // 与 Flutter Focus 一样，每次进入作用域只登记一次自动聚焦。
  bool _didAutofocus = false;

  bool _deactivated = false;
  bool _remount = false;

  /// 元素是否处于活动树；失活后不能再做祖先查找，延迟回调须先检查。挂载过程中视为活动。
  bool get _isActiveInTree => !_deactivated;

  void _checkAlive() {
    if (_disposed) throw StateError('DivElement 已卸载。');
  }

  /// 先在创建渲染对象时计算首帧，再按声明接入输入、焦点和子内容。
  @override
  void mount(Element? parent, Object? newSlot) {
    // super.mount 会同步调用 createBox，首帧求值前先接好父边。
    if (parent != null) _connectParent(parent);
    super.mount(parent, newSlot);
    final config = widget;
    final event = widgetEvent;
    final declaration = _style;
    // 普通声明没有交互、焦点或时钟需求。派生视图仍可在没有 child 时生成内容。
    if (event != null ||
        config.autofocus ||
        config.focusNode != null ||
        declaration != null && !StyleVariants.isPlain(declaration)) {
      if (event != null || _needsInput) _ensureInput().event = event;
      _syncFocus();
    }
    if (config.child == null && renderObject.semantics == null && config.runtimeType == Div) return;
    _updateContent(_syncChildListenable(config.child));
  }

  /// 复用节点和渲染盒，合并声明变化后同步子内容与焦点。
  @override
  void update(covariant Div newWidget) {
    _childNeedsUpdate = false;
    super.update(newWidget);
    _syncFocus();
    _updateContent(_syncChildListenable(newWidget.child));
  }

  /// 环境或内容来源变化时刷新，能原地更新的文本不会进入这里。
  @override
  void performRebuild() {
    super.performRebuild();
    if (_childNeedsUpdate) _updateContent(_syncChildListenable(widget.child));
  }

  /// 环境依赖变化后重新确认焦点所属的作用域。
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _focus?.reparent();
    _syncAutofocus();
  }

  /// 离树时断开父边、停表并撤下订阅，可通过 GlobalKey 再挂载。
  @override
  void deactivate() {
    _deactivated = true;
    _revision++;
    _unlinkParent();
    _parentFocus = null;
    final subscriptions = _subscriptions;
    if (subscriptions != null) {
      _subscriptions = null;
      for (final source in subscriptions) {
        source.removeBuildDependent(this);
      }
    }
    _timeline?.stop();
    _unsubscribeChildListenable();
    _childNeedsUpdate = false;
    _didAutofocus = false;
    super.deactivate();
  }

  /// 重新进入树时读取新父级和环境，不重播入场动画。
  @override
  void activate() {
    _deactivated = false;
    _remount = true;
    super.activate();
    // 换父时先恢复继承源；在随后的构建里与声明、环境一起提交。
    visitAncestorElements((parent) {
      _connectParent(parent);
      return false;
    });
    _syncChildListenable(widget.child);
    _childNeedsUpdate = _childNeedsUpdate || _childListenable != null || _child != null;
    markNeedsBuild();
    _focus?.reparent(activated: true);
    _syncAutofocus();
  }

  /// 永久释放输入、时间线、焦点与订阅。外部提供的焦点和内容来源仍归调用方。
  @override
  void unmount() {
    _disposed = true;
    _revision++;
    _unsubscribeChildListenable();
    _childNeedsUpdate = false;
    _focus?.dispose();
    // 构建失败后 Flutter 可能直接用 ErrorWidget 替换旧分支，残留后代不一定逐个离树。
    // 正常卸载时父边和子边都已在 deactivate 断开。
    _unlinkParent();
    if (_styleChildren != null) {
      _visitStyleChildren((child) => child._styleParent = null);
      _styleChildren = null;
    }
    _disposeInput();
    _timeline?.dispose();
    _timeline = null;
    _stateSource?.dispose();
    _stateSource = null;
    _varsBuildDeps?.dispose();
    _varsBuildDeps = null;
    _textStyleBuildDeps?.dispose();
    _textStyleBuildDeps = null;
    _selectionBuildDeps?.dispose();
    _selectionBuildDeps = null;
    _styleChanges?.dispose();
    _styleChanges = null;
    _style = null;
    super.unmount();
    _child = null;
  }

  /// 让派生内容在下一次构建时重新同步载荷，例如图片就绪或缩放改变。
  @protected
  void markContentNeedsBuild() {
    if (_updatingContent) return;
    _childNeedsUpdate = true;
    if (!_deactivated) markNeedsBuild();
  }

  /// 订阅与退订需要相等的实例方法引用；扩展方法的 tear-off 不保证相等。
  void _handleChildChanged() {
    final listenable = _childListenable;
    if (listenable == null) return;
    final value = listenable.value;
    // 内容模块自行判断能否原地更新，结构变化统一交回构建阶段。
    final content = renderObject.content;
    if (!_updatingContent &&
        !_childNeedsUpdate &&
        content != null &&
        DivContent.canUpdate(content, value) &&
        content.tryUpdatePayload(value)) {
      return;
    }
    _childNeedsUpdate = true;
    markNeedsBuild();
  }

  /// 仅在挂载和重新激活时连接。普通容器只跨过一次，不在后续更新时查树。
  void _connectParent(Element parent) {
    if (parent is DivElement) {
      _linkParent(parent);
      _parentFocus = parent._focus?.childParent ?? parent._parentFocus;
    } else {
      _linkParent(DivInheritance.nearest(parent));
    }
  }

  /// Widget、矢量图标占位与文本环境互斥，共用同一个 Element 插槽。
  void _replaceChild(Widget? next) {
    final child = _child = updateChild(_child, next, null);
    if (child is DivElement) child._syncParentFocus(_focus?.childParent ?? _parentFocus);
  }

  /// 由 Flutter 插入普通子盒，或按行内占位的顺序插入子项。
  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) {
    assert(renderObject.debugValidateChild(child));
    if (slot is IndexedSlot) {
      final after = slot.value?.renderObject;
      renderObject.insert(child as RenderBox, after: after as RenderBox?);
      return;
    }
    assert(slot == null);
    // 后代构建失败时，Flutter 会在原子树尚未摘除时插入错误占位。
    if (child is RenderErrorBox) renderObject.removeAll();
    assert(renderObject.childCount == 0);
    renderObject.insert(child as RenderBox);
  }

  /// 行内子项重排时移动已有的盒子，不重复挂载。
  @override
  void moveRenderObjectChild(RenderObject child, Object? oldSlot, Object? newSlot) {
    assert(newSlot is IndexedSlot<Element?>);
    final after = (newSlot! as IndexedSlot<Element?>).value?.renderObject;
    renderObject.move(child as RenderBox, after: after as RenderBox?);
  }

  /// 移除框架管理的渲染子项。
  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {
    renderObject.remove(child as RenderBox);
  }

  /// 访问当前内容所用的组件子树；空盒没有子节点。
  @override
  void visitChildren(ElementVisitor visitor) {
    final child = _child;
    if (child != null) visitor(child);
  }

  /// 当 Flutter 将子树移交给新父级时清空本节点的插槽。
  @override
  void forgetChild(Element child) {
    assert(identical(child, _child));
    _child = null;
    super.forgetChild(child);
  }
}
