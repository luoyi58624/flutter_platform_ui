// 独立的文本和图片文档选区。

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../../flutter_widgets.dart';
import '../../../extensions/target_platform.dart' show TargetPlatformExt;
import '../../../foundation/shortcut/shortcut.dart' show Shortcut;
import '../../../components/app/index.dart';
import '../../../components/basic/text/typography.dart' show P;
import '../../div/element/element.dart' show DivElement;
import '../../div/event/pointer/path.dart';
import '../../../events/event.dart';
import '../../div/event/engin.dart';
import '../../div/render/render.dart' show RenderDiv;
import '../../div/render/scroll_cursor_freeze.dart';
import '../../div/text/engine.dart' show CjkRun, DivTextParentData;
import '../../scroll/viewports/virtual/internal/render.dart' show RenderVirtualItems, VirtualSelectionObserver;
import '../../scroll/viewport.dart' show ScrollViewport;
import '../core/core.dart';
import '../core/geometry.dart';
import '../core/host.dart';
import '../core/session.dart';
import 'words.dart' if (dart.library.js_interop) 'words_web.dart' as platform;

part 'controller.dart';
part 'backend.dart';
part 'model.dart';
part 'registry.dart';
part 'render.dart';
part 'resolver.dart';

/// 让子树内的文字和图片可以跨组件选择、复制。
///
/// Flutter 原生的 `Text` 不参与此选区。
class const SelectionArea({
  super.key,
  required final Widget child,
  final bool enabled = true,
  final SelectionController? controller,
  final ValueChanged<String?>? onSelectionChanged,
  final double dragThreshold = SelectionSessionPolicy.defaultDragThreshold,
  final Duration? longPressDelay,
  final LongPressSelection longPressSelection = .word,
  final double longPressAutoScrollThreshold = SelectionSessionPolicy.defaultLongPressAutoScrollThreshold,
  final bool clearOnTapOutside = true,
  final bool clearOnEsc = true,
  final bool? longPressHaptics,
  final bool handleHaptics = false,
  final SelectionAutoScrollConfig? touchAutoScroll,
  final SelectionAutoScrollConfig? mouseAutoScroll,
  final double? verticalAutoScrollBeltExtent,
  final double? horizontalAutoScrollBeltExtent,
  final bool? showHandles,
  final bool? showToolbar,
  final bool showMagnifier = true,
  final bool contextMenuEnabled = true,
  final bool? hideHandlesWhileScrolling,
  final bool? hideDraggedHandle,
  final bool? hideHandleBehindMagnifier,
  final Set<PointerDeviceKind>? handleDragDevices,
}) extends StatefulWidget {
  this
    : assert(
        verticalAutoScrollBeltExtent == null ||
            verticalAutoScrollBeltExtent >= 0 && verticalAutoScrollBeltExtent < double.infinity,
      ),
      assert(
        horizontalAutoScrollBeltExtent == null ||
            horizontalAutoScrollBeltExtent >= 0 && horizontalAutoScrollBeltExtent < double.infinity,
      );

  @override
  State<SelectionArea> createState() => _SelectionViewState();
}

/// 文档根自己的焦点节点；落点切换时据此区分文档根与后代控件的焦点。
class SelectionRootFocusNode extends FocusNode {
  /// 创建不进 Tab 遍历的根焦点。
  SelectionRootFocusNode({super.debugLabel}) : super(skipTraversal: true);
}

class _SelectionViewState extends State<SelectionArea> {
  final FocusNode _rootFocusNode = SelectionRootFocusNode(debugLabel: 'SelectionArea');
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

  // 渲染树只传来源标识。外层宿主在 Widget 层取得起手根的控件和主题。
  static final _sources = Expando<SelectionStyleSource>();
  Object _source = Object();
  SelectionStyleSource? _styleSource() => _sources[_render?._currentSource ?? _source];

  Offset _local(Offset global) {
    final inverse = _render?._endpointInverse;
    return inverse == null ? global : MatrixUtils.transformPoint(inverse, global);
  }

  KeyEventResult _handleRootKeyEvent(FocusNode node, KeyEvent event) =>
      _render?.handleRootKeyEvent(event) ?? KeyEventResult.ignored;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !SelectionTextBoundary.blocks(context);
    final layer = Overlay.maybeOf(context);
    final colors = resolveSelectionColors(context);
    final style = Components.instance.selectionStyle;
    final look = (
      context: context,
      style: style,
      handles: widget.showHandles,
      toolbar: widget.showToolbar,
      magnifier: widget.showMagnifier,
      menu: widget.contextMenuEnabled,
      dragged: widget.hideDraggedHandle,
      scrolling: widget.hideHandlesWhileScrolling,
      behind: widget.hideHandleBehindMagnifier,
      devices: widget.handleDragDevices,
    );
    if (_sources[_source] != look) _sources[_source = Object()] = look;
    SelectionAutoScrollConfig scroll(SelectionAutoScrollConfig curve) => curve.withBeltExtents(
      vertical: widget.verticalAutoScrollBeltExtent,
      horizontal: widget.horizontalAutoScrollBeltExtent,
    );
    final policy = SelectionSessionPolicy(
      dragThreshold: widget.dragThreshold,
      longPressDelay:
          widget.longPressDelay ??
          (defaultTargetPlatform == TargetPlatform.iOS ? const Duration(milliseconds: 500) : touchLongPressDelay),
      longPressSelection: widget.longPressSelection,
      longPressAutoScrollThreshold: widget.longPressAutoScrollThreshold,
      clearOnTapOutside: widget.clearOnTapOutside,
      clearOnEsc: widget.clearOnEsc,
      enableContextMenu: widget.contextMenuEnabled && style.contextMenuBuilder != null,
      longPressHaptics: widget.longPressHaptics ?? !defaultTargetPlatform.isDesktop,
      handleHaptics: widget.handleHaptics,
      touchAutoScroll: scroll(widget.touchAutoScroll ?? SelectionAutoScrollConfig.touch),
      mouseAutoScroll: scroll(widget.mouseAutoScroll ?? SelectionAutoScrollConfig.documentMouse),
    );
    _rootFocusNode.canRequestFocus = enabled;
    return SelectionHost(
      session: _render?.session,
      handleColor: colors.background.withAlpha(255),
      enabled: enabled,
      styleSource: _styleSource,
      sourceChanges: _render?._sourceChanges,
      actions: _actions,
      actionsListenable: _render?.selectionChanges,
      tapRegionGroupId: _rootFocusNode,
      globalToLocal: _local,
      child: Focus(
        focusNode: _rootFocusNode,
        includeSemantics: false,
        onKeyEvent: _handleRootKeyEvent,
        child: TapRegion(
          groupId: _rootFocusNode,
          onTapOutside: (_) {
            if (_rootFocusNode.hasPrimaryFocus) _rootFocusNode.unfocus();
          },
          child: _DocumentView(this, layer, policy, enabled, colors, child: widget.child),
        ),
      ),
    );
  }
}

class const _DocumentView(
  final _SelectionViewState owner,
  final Object? layer,
  final SelectionSessionPolicy policy,
  final bool enabled,
  final ({Color background, Color? foreground}) colors, {
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderSelectionView createRenderObject(BuildContext context) {
    final render = RenderSelectionView(
      selectionLayer: layer,
      policy: policy,
      selectionColor: colors.background,
      selectionTextColor: colors.foreground,
      enabled: enabled,
      controller: owner.widget.controller,
      onSelectionChanged: owner.widget.onSelectionChanged,
      rootFocusNode: owner._rootFocusNode,
    ).._source = owner._source;
    owner._attachRender(render);
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, RenderSelectionView render) {
    render
      ..selectionLayer = layer
      ..session.policy = policy
      .._source = owner._source
      ..selectionColor = colors.background
      ..selectionTextColor = colors.foreground
      ..enabled = enabled
      ..controller = owner.widget.controller
      ..onSelectionChanged = owner.widget.onSelectionChanged;
  }

  @override
  void didUnmountRenderObject(RenderSelectionView renderObject) => owner._detachRender();
}
