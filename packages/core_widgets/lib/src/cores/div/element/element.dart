import 'package:flutter/foundation.dart' show ValueListenable, internal, protected;
import 'package:flutter/rendering.dart' show RenderErrorBox;
import 'package:flutter/widgets.dart';

import '../../../foundation/focus/focus.dart';
import '../event/engin.dart' show EventDetails, GestureDetails, EventFocusTarget;
import '../focus/keep_focus.dart' show KeepFocusScope;
import '../render/element_host.dart';
import '../render/div.dart';
import '../semantics/frame.dart';
import '../semantics/semantics.dart' show declaresSiblingBlocking;
import '../style/internal/dependency_scope.dart';
import '../../../foundation/benchmark_probe.dart' show BenchmarkProbe;
import '../style/internal/content.dart';
import '../../../styles/style/style.dart' show DivState, Style, StyleVariants;
import '../div.dart' show Div, DivContentAccess;
import 'content_binding.dart';

part '../focus/binding.dart';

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
  // 只为实际的 Widget 子树分配。动态增减 Focus 时复用样式宿主，避免销毁输入状态或 OverlayPortal。
  late final _contentKey = GlobalKey();
  ContentElementBinding? _contentBinding;
  ValueListenable<Object?>? _childListenable;
  bool _childNeedsUpdate = false;
  bool _updatingContent = false;

  /// 焦点集成：只有声明了焦点来源的视图才持有，见 [_FocusSources._syncFocus]。
  _DivFocus? _focus;

  // 与 Flutter Focus 一样，每次进入作用域只登记一次自动聚焦。
  bool _didAutofocus = false;

  bool _deactivated = false;

  /// 元素是否处于活动树；失活后不能再做祖先查找，延迟回调须先检查。挂载过程中视为活动。
  bool get _isActiveInTree => !_deactivated;

  Div get _div => widget as Div;

  /// 提交给渲染节点的样式。派生组件可在挂载和更新时合并自身声明与环境值。
  Style? get widgetStyle => _div.style;

  @override
  BuildContext get context => this;

  @override
  RenderDiv get renderDiv => renderObject as RenderDiv;

  /// 焦点节点已挂在 DivElement 上，不能再次 attach。通过不参与遍历和语义的
  /// Flutter Focus 向后代提供挂点，让原生 FocusScope / ExcludeFocus 保持原有顺序。
  @override
  Widget wrapFocusChild(Widget child) {
    final focus = _focus;
    if (focus == null) return child;
    return Focus(
      parentNode: focus.node,
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: !renderDiv.disabled,
      descendantsAreTraversable: !renderDiv.disabled,
      includeSemantics: false,
      child: child,
    );
  }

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
    _updateContent(_syncChildListenable(_div.child));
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
      _updateContent(_syncChildListenable(_div.child));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    renderDiv.setStyleParent(StyleDependencyScope.maybeHostOf(this));
    _focus?.reparent();
    _syncAutofocus();
  }

  @override
  void deactivate() {
    _unsubscribeChildListenable();
    _childNeedsUpdate = false;
    _deactivated = true;
    _didAutofocus = false;
    renderDiv.refreshTickerMode(active: false);
    super.deactivate();
  }

  @override
  void activate() {
    _deactivated = false;
    super.activate();
    renderDiv.refreshTickerMode();
    renderDiv.setStyleParent(StyleDependencyScope.maybeHostOf(this));
    _syncChildListenable(_div.child);
    _childNeedsUpdate = _childNeedsUpdate || _childListenable != null;
    markNeedsBuild();
    _focus?.reparent(activated: true);
    _syncAutofocus();
  }

  @override
  void unmount() {
    _unsubscribeChildListenable();
    _childNeedsUpdate = false;
    // 元素已失活，摘除焦点挂点与全局登记，不再回写渲染层。
    _focus?.dispose();
    super.unmount();
    // 外部保留旧 Element 时也应释放内容模块持有的子树引用。
    _child = null;
    _contentBinding?.dispose(unmounting: true);
    _contentBinding = null;
  }

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) {
    assert(renderDiv.debugValidateChild(child));
    if (slot is IndexedSlot) {
      final after = slot.value?.renderObject;
      renderDiv.insert(child as RenderBox, after: after as RenderBox?);
      return;
    }
    assert(slot == null);
    // 后代构建失败时，Flutter 会在原子树尚未摘除时插入错误占位。
    if (child is RenderErrorBox) renderDiv.removeAll();
    assert(renderDiv.childCount == 0);
    renderDiv.insert(child as RenderBox);
  }

  @override
  void moveRenderObjectChild(RenderObject child, Object? oldSlot, Object? newSlot) {
    assert(newSlot is IndexedSlot<Element?>);
    final after = (newSlot! as IndexedSlot<Element?>).value?.renderObject;
    renderDiv.move(child as RenderBox, after: after as RenderBox?);
  }

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {
    renderDiv.remove(child as RenderBox);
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
    final content = renderDiv.content;
    if (!_updatingContent &&
        !_childNeedsUpdate &&
        _child == null &&
        content != null &&
        DivContent.canUpdate(content, value) &&
        content.tryUpdatePayload(value)) {
      return;
    }
    _childNeedsUpdate = true;
    markNeedsBuild();
  }

  /// 子类在顶层监听值解包后转换混排结构。普通标量的原地更新不经过这里。
  @protected
  Object? resolveContent(Object? child) => _div.resolveChild(child);

  void _updateContent(Object? child) {
    _childNeedsUpdate = false;
    _updatingContent = true;
    try {
      // 子类仍可把 null 转为内容；真正的空盒不必进子树替换和载荷清理流程。
      final next = resolveContent(child);
      if (next != null ||
          _div.semantics != null ||
          _child != null ||
          _contentBinding != null ||
          renderDiv.content != null) {
        _rebuildChildrenAndPayload(next);
      }
      // 已持焦的子树换父时主焦点没变，Flutter 不会另发焦点通知。
      _focus?.syncWithin();
    } finally {
      _updatingContent = false;
    }
  }

  void _rebuildChildrenAndPayload(Object? child) {
    if (child is Widget) assert(_debugAssertNoFlutterParentDataWidget(child));
    final semantics = _div.semantics;
    // 只有声明兄弟阻断的视图需要独立外层宿主；普通语义继续沿用原结构。
    if (semantics != null && declaresSiblingBlocking(semantics)) {
      Widget? boundaryChild;
      var mergeScalarSemantics = false;
      if (child is Widget) {
        boundaryChild = child;
      } else if (child != null) {
        boundaryChild = DivContent.semanticsChild(child, _div.style);
        if (boundaryChild == null) {
          mergeScalarSemantics = true;
          boundaryChild = Div(
            style: Style(textOptions: _div.style?.textOptions),
            child: child,
          );
          // 原先标量内容与显式名称共用节点；保留显式名称覆盖内容名称的行为。
          final properties = semantics.properties;
          if (properties.label != null || properties.attributedLabel != null) {
            boundaryChild = ExcludeSemantics(child: boundaryChild);
          }
        }
      }
      child = DivSemanticsFrame(host: renderDiv, mergeScalarSemantics: mergeScalarSemantics, child: boundaryChild);
    } else if (semantics?.container == true && child != null) {
      final boundaryChild = child is Widget ? child : DivContent.semanticsChild(child, _div.style);
      if (boundaryChild != null) child = DivSemanticsFrame(host: renderDiv, child: boundaryChild);
    }
    if (child == null || child is Widget) {
      _contentBinding?.dispose();
      _contentBinding = null;
      renderDiv.updateContent(null);
      _child = updateChild(
        _child,
        child == null
            ? null
            : wrapFocusChild(StyleDependencyScope(key: _contentKey, host: renderDiv, child: child as Widget)),
        null,
      );
      return;
    }
    if (_child != null) _child = updateChild(_child, null, null);
    final current = renderDiv.content;
    if (current != null && !DivContent.canUpdate(current, child)) {
      // 先按旧模块的插槽协议撤下子树，再由渲染宿主切换内容。
      _contentBinding?.dispose();
      _contentBinding = null;
    }
    renderDiv.updateContent(child);
    _contentBinding ??= renderDiv.content!.createElementBinding(this);
    _contentBinding!.update();
  }

  static bool _debugAssertNoFlutterParentDataWidget(Object child) {
    if (child is! ParentDataWidget) return true;
    throw FlutterError(
      'Div.child 不接受 Flutter ParentDataWidget (${child.runtimeType})。\n'
      'Positioned 应直接放在配套的 Stack 中，Expanded、Flexible、Spacer 应直接放在 Flex 中；\n'
      'Div 只保留单 child 盒布局；多子布局请直接使用 Flutter 官方布局组件。',
    );
  }
}
