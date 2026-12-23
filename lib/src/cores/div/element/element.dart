import 'package:flutter/foundation.dart' show ValueListenable, internal, protected;
import 'package:flutter/gestures.dart' show GestureBinding, PointerDownEvent, PointerEvent;
import 'package:flutter/rendering.dart' show RenderErrorBox;
import 'package:flutter/services.dart' show HardwareKeyboard, LogicalKeyboardKey;

import '../../../official_widgets.dart';
import '../event/event.dart' show EventDetails, FocusReason, GestureDetails, EventFocusTarget;
import '../focus/keep_focus.dart' show KeepFocusScope;
import '../render/element_host.dart';
import '../render/div.dart';
import '../semantics/frame.dart';
import '../semantics/semantics.dart' show declaresSiblingBlocking;
import '../style/cascade/spec.dart';
import '../style/dependency_scope.dart';
import '../style/internal/benchmark_probe.dart' show BenchmarkProbe;
import '../style/internal/content.dart';
import '../style/state/state.dart';
import '../style/style.dart' show Style;
import '../div.dart' show Div;
import 'content_binding.dart';

part '../focus/binding.dart';
part '../focus/indicator.dart';
part '../focus/origin.dart';

/// Div 的 Element：负责渲染树挂载、样式/事件推送与最小焦点集成。
///
/// 焦点只做三件事：把节点挂到最近的 Flutter [Focus]（无则根 scope）、把
/// 三态（focus / focusWithin / focusVisible）同步给渲染层、转发指针聚焦与
/// 键盘回调。Tab/方向键遍历、焦点恢复、区域归属一律交给 Flutter。
@internal
class DivElement extends RenderObjectElement implements ContentElementHost, RenderElementHost {
  /// 为 [Div] 创建元素，并按声明管理内容、样式依赖与焦点。
  DivElement(Div super.widget);

  Element? _child;
  ContentElementBinding? _contentBinding;
  ValueListenable<Object?>? _childListenable;
  bool _childNeedsUpdate = false;
  bool _updatingContent = false;

  /// 焦点集成：只有声明了焦点来源的视图才持有，见 [_FocusSources._syncFocus]。
  _ViewFocus? _focus;

  // 与 Flutter Focus 一样，每次进入作用域只登记一次自动聚焦。
  bool _didAutofocus = false;

  bool _deactivated = false;

  /// 元素是否处于活动树；失活后不能再做祖先查找，延迟回调须先检查。挂载过程中视为活动。
  bool get _isActiveInTree => !_deactivated;

  Div get _view => widget as Div;
  RenderDiv get _renderView => renderObject as RenderDiv;

  /// 提交给渲染节点的样式。派生组件可在挂载和更新时合并自身声明与环境值。
  Style? get widgetStyle => _view.style;

  @override
  BuildContext get context => this;

  @override
  RenderDiv get renderView => _renderView;

  @override
  void markContentNeedsBuild() {
    if (_updatingContent) return;
    _childNeedsUpdate = true;
    if (!_deactivated) markNeedsBuild();
  }

  @override
  Element? updateContentChild(Element? child, Widget? widget, Object? slot) => updateChild(child, widget, slot);

  @override
  List<Element> updateContentChildren(List<Element> children, List<Widget> widgets, Set<Element>? forgottenChildren) =>
      updateChildren(children, widgets, forgottenChildren: forgottenChildren);

  // --- RenderElementHost ---------------------------------------------------

  @override
  ValueListenable<TickerModeData> get tickerModeNotifier => TickerMode.getValuesNotifier(this);

  @override
  bool get acceptsPointerFocus => _focus?.acceptsPointer ?? false;

  @override
  void requestPointerFocus(PointerDownEvent event, Offset localPosition) =>
      _focus?.requestFromPointer(event, localPosition);

  @override
  bool? get hasPrimaryFocus => _focus?.node.hasPrimaryFocus;

  @internal
  @override
  EventFocusTarget? get eventFocus => _focus;

  // --- Element lifecycle -------------------------------------------------

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    // 焦点宿主先于子树建立：子节点 reparent 时才能找到本节点作为父。
    _syncFocus();
    _updateContent(_syncChildListenable(_view.child));
  }

  @override
  void update(covariant Div newWidget) {
    _childNeedsUpdate = false;
    super.update(newWidget);
    _syncFocus();
    _updateContent(_syncChildListenable(newWidget.child));
  }

  @override
  void performRebuild() {
    super.performRebuild();
    if (_childNeedsUpdate) {
      _updateContent(_syncChildListenable(_view.child));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _renderView.setStyleParent(StyleDependencyScope.maybeHostOf(this));
    _focus?.dependenciesChanged();
    _syncAutofocus();
  }

  @override
  void deactivate() {
    _unsubscribeChildListenable();
    _childNeedsUpdate = false;
    _deactivated = true;
    _didAutofocus = false;
    _renderView.refreshTickerMode(active: false);
    super.deactivate();
  }

  @override
  void activate() {
    _deactivated = false;
    super.activate();
    _renderView.refreshTickerMode();
    _renderView.setStyleParent(StyleDependencyScope.maybeHostOf(this));
    _syncChildListenable(_view.child);
    _childNeedsUpdate = _childNeedsUpdate || _childListenable != null;
    markNeedsBuild();
    _focus?.reparent();
    _syncAutofocus();
  }

  @override
  void unmount() {
    _unsubscribeChildListenable();
    _childNeedsUpdate = false;
    // 卸载时元素已失活：只摘节点、收环位与全局登记，不再回写渲染层，也不上提后代。
    _focus?.dispose(reparentDescendants: false);
    super.unmount();
    // 外部保留旧 Element 时也应释放内容模块持有的子树引用。
    _child = null;
    _contentBinding?.dispose(unmounting: true);
    _contentBinding = null;
  }

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) {
    assert(_renderView.debugValidateChild(child));
    if (slot is IndexedSlot) {
      final after = slot.value?.renderObject;
      _renderView.insert(child as RenderBox, after: after as RenderBox?);
      return;
    }
    assert(slot == null);
    // 后代构建失败时，Flutter 会在原子树尚未摘除时插入错误占位。
    if (child is RenderErrorBox) _renderView.removeAll();
    assert(_renderView.childCount == 0);
    _renderView.insert(child as RenderBox);
  }

  @override
  void moveRenderObjectChild(RenderObject child, Object? oldSlot, Object? newSlot) {
    assert(newSlot is IndexedSlot<Element?>);
    final after = (newSlot! as IndexedSlot<Element?>).value?.renderObject;
    _renderView.move(child as RenderBox, after: after as RenderBox?);
  }

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {
    _renderView.remove(child as RenderBox);
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    final child = _child;
    if (child != null) visitor(child);
    _contentBinding?.visitChildren(visitor);
  }

  @override
  void forgetChild(Element child) {
    if (child == _child) {
      _child = null;
    } else {
      final forgotten = _contentBinding?.forgetChild(child) ?? false;
      assert(forgotten);
    }
    super.forgetChild(child);
  }

  Object? _syncChildListenable(Object? child) {
    final listenable = child is ValueListenable<Object?> ? child : null;
    if (!identical(_childListenable, listenable)) {
      _unsubscribeChildListenable();
      _childListenable = listenable;
      listenable?.addListener(_handleChildChanged);
    }
    return listenable == null ? child : listenable.value;
  }

  void _unsubscribeChildListenable() {
    _childListenable?.removeListener(_handleChildChanged);
    _childListenable = null;
  }

  void _handleChildChanged() {
    final listenable = _childListenable;
    if (listenable == null) return;
    final value = listenable.value;
    // 内容模块自行判断能否原地更新，结构变化统一交回构建阶段。
    final content = _renderView.content;
    if (!_updatingContent &&
        !_childNeedsUpdate &&
        _child == null &&
        content != null &&
        ViewContent.canUpdate(content, value) &&
        content.tryUpdatePayload(value)) {
      return;
    }
    _childNeedsUpdate = true;
    markNeedsBuild();
  }

  /// 子类在顶层监听值解包后转换混排结构。普通标量的原地更新不经过这里。
  @protected
  Object? resolveContent(Object? child) => child;

  void _updateContent(Object? child) {
    _childNeedsUpdate = false;
    _updatingContent = true;
    try {
      _rebuildChildrenAndPayload(resolveContent(child));
    } finally {
      _updatingContent = false;
    }
  }

  void _rebuildChildrenAndPayload(Object? child) {
    if (child is Widget) assert(_debugAssertNoFlutterParentDataWidget(child));
    final semantics = _view.semantics;
    // 只有声明兄弟阻断的视图需要独立外层宿主；普通语义继续沿用原结构。
    if (semantics != null && declaresSiblingBlocking(semantics)) {
      Widget? boundaryChild;
      var mergeScalarSemantics = false;
      if (child is Widget) {
        boundaryChild = child;
      } else if (child != null) {
        boundaryChild = ViewContent.semanticsChild(child, _view.style);
        if (boundaryChild == null) {
          mergeScalarSemantics = true;
          boundaryChild = Div(
            style: Style(textOptions: _view.style?.textOptions),
            child: child,
          );
          // 原先标量内容与显式名称共用节点；保留显式名称覆盖内容名称的行为。
          final properties = semantics.properties;
          if (properties.label != null || properties.attributedLabel != null) {
            boundaryChild = ExcludeSemantics(child: boundaryChild);
          }
        }
      }
      child = ViewSemanticsFrame(host: _renderView, mergeScalarSemantics: mergeScalarSemantics, child: boundaryChild);
    } else if (semantics?.container == true && child != null) {
      final boundaryChild = child is Widget ? child : ViewContent.semanticsChild(child, _view.style);
      if (boundaryChild != null) child = ViewSemanticsFrame(host: _renderView, child: boundaryChild);
    }
    if (child == null || child is Widget) {
      _contentBinding?.dispose();
      _contentBinding = null;
      _renderView.updateContent(null);
      _child = updateChild(
        _child,
        child == null ? null : StyleDependencyScope(host: _renderView, child: child as Widget),
        null,
      );
      return;
    }
    if (_child != null) _child = updateChild(_child, null, null);
    final current = _renderView.content;
    if (current != null && !ViewContent.canUpdate(current, child)) {
      // 先按旧模块的插槽协议撤下子树，再由渲染宿主切换内容。
      _contentBinding?.dispose();
      _contentBinding = null;
    }
    _renderView.updateContent(child);
    _contentBinding ??= _renderView.content!.createElementBinding(this);
    _contentBinding!.update();
  }

  static bool _debugAssertNoFlutterParentDataWidget(Object child) {
    if (child is! ParentDataWidget) return true;
    throw FlutterError(
      'Div.child 不接受 Flutter ParentDataWidget (${child.runtimeType})。\n'
      'Positioned、Expanded、Flexible、Spacer 等只能直接放在对应的 Flutter Stack 或 Flex 中；\n'
      'Div 只保留单 child 盒布局；多子布局请直接使用 Flutter 官方布局组件。',
    );
  }
}
