// 独立的文本和图片文档选区。

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../scroll/internal/sliver/render.dart' show RenderNaturalSliver, SliverSelectionObserver;
import '../../scroll/internal/viewport.dart' show ScrollViewport;
import '../../div/event/dispatcher.dart';

import '../../div/event/event.dart';

import '../../div/render/scroll_cursor_freeze.dart';
import '../../div/text/engine.dart' show CjkRun;

import '../core/core.dart';
import '../core/geometry.dart';
import '../core/host.dart';
import '../core/session.dart';
part 'controller.dart';
part 'backend.dart';
part 'model.dart';
part 'registry.dart';
part 'render.dart';
part 'resolver.dart';

/// 文档选中组件
class ElDocsSelection extends StatefulWidget {
  /// 创建类似浏览器的文档选中区域
  const ElDocsSelection({
    super.key,
    required this.child,
    this.enabled = true,
    this.controller,
    this.onSelectionChanged,
  });

  /// 被包裹的子树。
  final Widget child;

  /// 是否启用选中能力（整棵子树级）。
  final bool enabled;

  /// 外部控制器。
  final ElSelectionController? controller;

  /// 选区变化回调。null 表示清空。
  final ValueChanged<String?>? onSelectionChanged;

  @override
  State<ElDocsSelection> createState() => _SelectionViewState();
}

/// 文档根自己的焦点节点；落点切换时据此区分文档根与后代控件的焦点。
class SelectionRootFocusNode extends FocusNode {
  /// 创建不进 Tab 遍历的根焦点。
  SelectionRootFocusNode({super.debugLabel}) : super(skipTraversal: true);
}

class _SelectionViewState extends State<ElDocsSelection> {
  final FocusNode _rootFocusNode = SelectionRootFocusNode(debugLabel: 'ElDocsSelection');
  RenderSelectionView? _render;
  bool _bindingScheduled = false;
  bool _disposing = false;

  @visibleForTesting
  int debugChromeSetStateCount = 0;

  @override
  void dispose() {
    _disposing = true;
    _render = null;
    _rootFocusNode.dispose();
    super.dispose();
  }

  void _attachRender(RenderSelectionView render) {
    if (identical(_render, render)) return;
    _render = render;
    _refreshBinding();
  }

  void _detachRender() {
    _render = null;
    _refreshBinding();
  }

  void _refreshBinding() {
    if (_disposing || _bindingScheduled) return;
    _bindingScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _bindingScheduled = false;
      if (mounted && !_disposing) {
        debugChromeSetStateCount++;
        setState(() {});
      }
    });
  }

  void _copy({required bool toolbar}) {
    final render = _render;
    if (render == null) return;
    unawaited(render.copySelection());
    if (toolbar) render.clearSelection();
  }

  SelectionActions _actions({required bool toolbar}) {
    final render = _render;
    return SelectionActions(
      copy: () => _copy(toolbar: toolbar),
      selectAll: () => _render?.selectAllInPointerScope(),
      selectedText: () => _render?.selectionInfo,
      dismiss: () => _render?.clearSelection(),
      canCopy: render?.hasSelection ?? false,
      canSelectAll: widget.enabled,
    );
  }

  Offset _chromeGlobalToLocal(Offset global) {
    const pad = Offset(selectionChromeOverflowPad, selectionChromeOverflowPad);
    final transform = _render?.endpointsGlobalToLocalTransform;
    return transform == null ? global + pad : MatrixUtils.transformPoint(transform, global) + pad;
  }

  KeyEventResult _handleRootKeyEvent(FocusNode node, KeyEvent event) =>
      _render?.handleRootKeyEvent(event) ?? KeyEventResult.ignored;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !SelectionTextBoundary.blocks(context);
    final layer = Overlay.maybeOf(context);
    final behavior = ElSelectionConfiguration.of(context);
    final visibility = (
      handles: behavior.showHandles != false,
      magnifier: behavior.showMagnifier != false,
      toolbar: behavior.showToolbar != false,
      contextMenu: behavior.contextMenuEnabled,
    );
    final colors = resolveSelectionColors(context);
    final policy = SelectionSessionPolicy(
      behavior: behavior,
      dragThreshold: behavior.resolveDragThreshold(context),
      longPressDelay: behavior.resolveLongPressDelay(context),
      longPressSelection: behavior.resolveLongPressSelection(context),
      longPressAutoScrollThreshold: behavior.resolveLongPressAutoScrollThreshold(context),
      clearOnTapOutside: behavior.resolveClearOnTapOutside(context),
      clearOnEsc: behavior.resolveClearOnEsc(context),
      enableContextMenu: behavior.contextMenuEnabled,
      longPressHaptics: behavior.resolveLongPressHaptics(context),
      handleHaptics: behavior.resolveHandleHaptics(context),
      touchAutoScroll: behavior.resolveTouchAutoScroll(context),
      mouseAutoScroll: behavior.resolveMouseAutoScroll(context),
    );
    _rootFocusNode.canRequestFocus = enabled;
    return SelectionHost(
      session: _render?.session,
      handleColor: colors.background.withAlpha(255),
      enabled: enabled,
      visibility: visibility,
      visibilityListenable: _render?.chromeVisibilityListenable,
      actions: _actions,
      actionsListenable: _render?.selectionChanges,
      tapRegionGroupId: _rootFocusNode,
      globalToLocal: _chromeGlobalToLocal,
      child: Focus(
        focusNode: _rootFocusNode,
        includeSemantics: false,
        onKeyEvent: _handleRootKeyEvent,
        child: TapRegion(
          groupId: _rootFocusNode,
          onTapOutside: (_) {
            if (_rootFocusNode.hasPrimaryFocus) _rootFocusNode.unfocus();
          },
          child: SelectionRenderWidget(
            selectionLayer: layer,
            policy: policy,
            chromeVisibility: visibility,
            selectionColor: colors.background,
            selectionTextColor: colors.foreground,
            enabled: enabled,
            controller: widget.controller,
            onSelectionChanged: widget.onSelectionChanged,
            onRenderAttached: _attachRender,
            onRenderDetached: _detachRender,
            rootFocusNode: _rootFocusNode,
            child: DefaultSelectionStyle(selectionColor: colors.background, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// 文档内容与公共会话之间的渲染桥，配置作为一个整体传递。
class SelectionRenderWidget extends SingleChildRenderObjectWidget {
  const SelectionRenderWidget({
    super.key,
    required super.child,
    required this.selectionLayer,
    required this.policy,
    this.chromeVisibility = defaultSelectionChromeVisibility,
    required this.selectionColor,
    required this.selectionTextColor,
    required this.enabled,
    required this.controller,
    required this.onSelectionChanged,
    required this.onRenderAttached,
    required this.onRenderDetached,
    required this.rootFocusNode,
  });

  final Object? selectionLayer;
  final SelectionSessionPolicy policy;
  final SelectionChromeVisibility chromeVisibility;
  final Color selectionColor;
  final Color? selectionTextColor;
  final bool enabled;
  final ElSelectionController? controller;
  final ValueChanged<String?>? onSelectionChanged;
  final void Function(RenderSelectionView) onRenderAttached;
  final VoidCallback onRenderDetached;
  final FocusNode? rootFocusNode;

  @override
  RenderSelectionView createRenderObject(BuildContext context) => RenderSelectionView(
    selectionLayer: selectionLayer,
    policy: policy,
    chromeVisibility: chromeVisibility,
    selectionColor: selectionColor,
    selectionTextColor: selectionTextColor,
    enabled: enabled,
    controller: controller,
    onSelectionChanged: onSelectionChanged,
    rootFocusNode: rootFocusNode,
  );

  @override
  void updateRenderObject(BuildContext context, RenderSelectionView renderObject) {
    renderObject
      ..selectionLayer = selectionLayer
      ..selectionPolicy = policy
      ..chromeVisibility = chromeVisibility
      ..selectionColor = selectionColor
      ..selectionTextColor = selectionTextColor
      ..enabled = enabled
      ..controller = controller
      ..onSelectionChanged = onSelectionChanged
      ..rootFocusNode = rootFocusNode;
  }

  @override
  SingleChildRenderObjectElement createElement() => _SelectionRenderElement(this);
}

class _SelectionRenderElement extends SingleChildRenderObjectElement {
  _SelectionRenderElement(SelectionRenderWidget super.widget);

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    (widget as SelectionRenderWidget).onRenderAttached(renderObject as RenderSelectionView);
  }

  @override
  void update(SelectionRenderWidget newWidget) {
    super.update(newWidget);
    newWidget.onRenderAttached(renderObject as RenderSelectionView);
  }

  @override
  void unmount() {
    (widget as SelectionRenderWidget).onRenderDetached();
    super.unmount();
  }
}
