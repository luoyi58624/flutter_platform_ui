import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import '../../official_widgets.dart';

import '../selection/core/boundary.dart' show SelectionGeometryObserver, SelectionItemVisibility;

import 'position.dart' show ElScrollHostPosition;

part 'box/base.dart';
part 'box/single.dart';
part 'box/multi.dart';
part 'sliver/viewport.dart';

/// 刷新间隙变化时只更新视口布局，不重新测量常驻项。
abstract interface class RefreshViewport {
  void markNeedsRefreshLayout();
}

/// 盒视口只读取刷新节点的布局与绘制信息，不参与刷新状态管理。
abstract interface class RenderBoxRefresh implements RenderBox {
  /// 刷新指示器为正文让出的滚动距离。
  double get gap;

  /// 当前是否绘制指示器。
  bool get active;

  /// 让位式先画指示器再画正文，悬浮式最后画指示器。
  bool get movesContent;
}

/// 跨 [ScrollPosition] 换绑存活的滚动偏移监听通道。
///
/// Scrollable 在依赖或物理变化时会重建 ScrollPosition 实例，长期监听直接挂在旧实例上
/// 会在换绑后失聪；视口持有本中继并在 offset 换绑时转接。
class ScrollOffsetRelay extends ChangeNotifier {
  /// 视口在滚动偏移变化时转发。
  void notify() => notifyListeners();
}

/// 选区、编辑器与拖放共用的滚动视口能力。
abstract interface class ScrollViewport implements RenderBox {
  /// 当前滚动位置。
  ScrollPosition get position;

  /// 滚动偏移变更的稳定监听通道，长期监听必须挂这里而不是 `position.addListener`。
  Listenable get scrollOffsetListenable;

  /// 滚动主轴。
  Axis get axis;

  /// 滚动方向。
  AxisDirection get axisDirection;

  /// 正文可滚动区域的本地矩形。
  Rect get contentViewportRect;

  /// 选区拖动期间把命中的滚轮信号交给本视口滚动。
  bool dispatchSelectionPointerSignal(PointerSignalEvent event);

  /// 选区自动滚动：按滚动位置方向的增量滚动（调用方已处理反向轴），返回实际移动的像素。
  double applySelectionAutoScrollDelta(double delta);

  /// 内容区拖拽滚动认领的 pointer 种类。
  Set<PointerDeviceKind> get effectiveContentDragDevices;
}

/// 普通视口和 Sliver 视口共用滚动监听、选区与拖放逻辑。
mixin _ScrollViewportMixin on RenderBox implements ScrollViewport, SelectionItemVisibility {
  final _relay = ScrollOffsetRelay();
  Set<PointerDeviceKind> _dragDevices = const {};
  SelectionGeometryObserver? _selectionObserver;
  ViewportOffset get offset;

  @override
  ScrollPosition get position => offset as ScrollPosition;

  @override
  Listenable get scrollOffsetListenable => _relay;

  @override
  Rect get contentViewportRect => Offset.zero & size;

  @override
  Set<PointerDeviceKind> get effectiveContentDragDevices => _dragDevices;

  set dragDevices(Set<PointerDeviceKind> value) => _dragDevices = value;

  void _onScroll() => _relay.notify();

  void _offsetChanged(ViewportOffset previous) {
    final previousPixels = previous.hasPixels ? previous.pixels : null;
    if (attached) {
      previous.removeListener(_onScroll);
      offset.addListener(_onScroll);
    }
    // Scrollable 的依赖变化时会重建位置并继承旧偏移。偏移未变时，通知会让选区误判为滚动。
    final pixels = offset.hasPixels ? offset.pixels : null;
    if (pixels != previousPixels) _relay.notify();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    offset.addListener(_onScroll);
    _selectionObserver = null;
    for (RenderObject? node = parent; node != null; node = node.parent) {
      if (node is SelectionGeometryObserver) {
        _selectionObserver = node as SelectionGeometryObserver;
        break;
      }
    }
  }

  @override
  void detach() {
    offset.removeListener(_onScroll);
    _selectionObserver = null;
    super.detach();
  }

  bool _syncSelection() {
    // 框选拖动中新挂载的对象要在本帧绘制前登记几何；登记改变选中样式时重新布局。
    // 观察方要读取子项尺寸并同步选中样式，放在布局回调里执行才允许这些读写。
    var changed = false;
    final observer = _selectionObserver;
    if (observer != null) {
      invokeLayoutCallback<BoxConstraints>((_) => changed = observer.selectionLayoutChanged());
    }
    return changed;
  }

  /// 官方 Sliver 会保留缓存区与恰好贴边的子项；只有与视口及祖先裁剪有交集的才算可见。
  @override
  bool isSelectionItemAvailable(RenderObject descendant, {required bool visibleOnly}) {
    if (!descendant.attached || descendant is! RenderBox || !descendant.hasSize) return false;
    if (!visibleOnly) return true;
    var bounds = MatrixUtils.transformRect(
      descendant.getTransformTo(this),
      Offset.zero & descendant.size,
    ).intersect(contentViewportRect);
    if (bounds.isEmpty) return false;
    RenderObject child = this;
    for (RenderObject? ancestor = parent; ancestor != null; ancestor = ancestor.parent) {
      bounds = MatrixUtils.transformRect(child.getTransformTo(ancestor), bounds);
      final clip = ancestor.describeApproximatePaintClip(child);
      if (clip != null) bounds = bounds.intersect(clip);
      if (bounds.isEmpty) return false;
      child = ancestor;
    }
    return true;
  }

  @override
  void dispose() {
    _relay.dispose();
    super.dispose();
  }

  // 仅不透明宿主认领空白区域，同时让框选、拖放能从命中点沿父链找到视口。
  @override
  bool hitTestSelf(Offset position) => acceptsEmptyHit;

  bool acceptsEmptyHit = true;

  @override
  bool dispatchSelectionPointerSignal(PointerSignalEvent event) {
    final position = offset;
    if (position is! ElScrollHostPosition) return false;
    if (event is PointerScrollInertiaCancelEvent) {
      position.cancelPointerScroll();
      return true;
    }
    return event is PointerScrollEvent && position.handlePointerSignal(event);
  }

  @override
  double applySelectionAutoScrollDelta(double delta) {
    final position = offset;
    if (position is! ScrollPosition || !position.hasPixels || !position.hasContentDimensions) return 0;
    final target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    final applied = target - position.pixels;
    if (applied.abs() <= precisionErrorTolerance) return 0;
    position.jumpTo(target);
    return applied;
  }
}
