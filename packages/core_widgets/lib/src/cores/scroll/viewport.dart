import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance, ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show MouseTrackerAnnotation;

import '../../../flutter_widgets.dart';
import '../selection/core/boundary.dart' show SelectionGeometryObserver, SelectionItemVisibility;
import 'viewports/virtual/internal/segment_index.dart';
import 'viewports/virtual/internal/render.dart' show ItemRenderBoundary, RenderVirtualItems;
import 'viewports/virtual/internal/layout.dart' show VirtualConstraints, VirtualSegment;
import 'position.dart' show ScrollHitTest, ScrollHostPosition, ScrollViewport;

export 'position.dart' show ScrollViewport;

part 'viewports/base.dart';
part 'viewports/custom.dart';
part 'viewports/single/viewport.dart';
part 'viewports/virtual/viewport.dart';

/// 仅在断言模式下观察滚动候选与实际绘制，供工作量回归使用。
class ViewportProbe {
  static void Function(String phase)? onVisit;
  static bool visit(String phase) {
    onVisit?.call(phase);
    return true;
  }
}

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

/// 转发视口的像素变化，换绑位置时保留选区和拖放的订阅。
class _ScrollOffsetRelay extends ChangeNotifier {
  /// 视口在滚动偏移变化时转发。
  void notify() => notifyListeners();
}

/// 帧尾省略正文命中时保留当前系统光标。defer 会改用外层光标或默认箭头。
final class _WheelCursorHold extends MouseTrackerAnnotation implements HitTestTarget {
  const _WheelCursorHold() : super(cursor: .uncontrolled);

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {}
}

/// 普通视口和虚拟视口共用滚动监听、选区与拖放逻辑。
mixin _ScrollViewportMixin on RenderBox implements ScrollViewport, SelectionItemVisibility {
  final _relay = _ScrollOffsetRelay();
  Set<PointerDeviceKind> _dragDevices = const {};
  SelectionGeometryObserver? _selectionObserver;
  ScrollHostPosition get offset;

  @override
  ScrollHostPosition get position => offset;

  @override
  AxisDirection get axisDirection => offset.axisDirection;

  @override
  Axis get axis => offset.axis;

  @override
  Listenable get scrollOffsetListenable => _relay;

  @override
  Rect get contentViewportRect => Offset.zero & size;

  @override
  Set<PointerDeviceKind> get effectiveContentDragDevices => _dragDevices;

  set dragDevices(Set<PointerDeviceKind> value) => _dragDevices = value;

  void _onScroll() => _relay.notify();

  void _offsetChanged(ScrollHostPosition previous) {
    if (attached) {
      previous.removeListener(_onScroll);
      offset.addListener(_onScroll);
    }
    // 偏移未变时，通知会让选区误判为滚动。
    if (offset.pixels != previous.pixels) _relay.notify();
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

  /// 虚拟视口会保留缓存区与恰好贴边的子项；只有与视口及祖先裁剪有交集的才算可见。
  @override
  bool isSelectionItemAvailable(RenderObject descendant, {required bool visibleOnly}) {
    if (!descendant.attached || descendant is! RenderBox || !descendant.hasSize) return false;
    if (!visibleOnly) return true;
    // 自定义正文可能还包含独立裁剪带；不能只取最终的视口交集。
    RenderObject child = descendant;
    var bounds = Offset.zero & descendant.size;
    for (RenderObject? ancestor = child.parent; ancestor != null; ancestor = ancestor.parent) {
      bounds = MatrixUtils.transformRect(child.getTransformTo(ancestor), bounds);
      if (ancestor == this) bounds = bounds.intersect(contentViewportRect);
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

  /// 自定义正文可按 Flutter 的标准协议描述被固定区遮挡后的有效窗口。
  RenderAbstractViewport? get _revealDelegate => null;

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final delegate = _revealDelegate;
    if (delegate != null) {
      for (var node = target.parent; node != null && node != this; node = node.parent) {
        if (node != delegate) continue;
        final reveal = delegate.getOffsetToReveal(target, alignment, rect: rect, axis: offset.axis);
        return .new(offset: reveal.offset, rect: MatrixUtils.transformRect(delegate.getTransformTo(this), reveal.rect));
      }
    }
    // 全部子项都保留真实变换，可直接从目标现在的视口坐标求出所需位移。
    final bounds = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds);
    final leading = switch (axisDirection) {
      .down => bounds.top,
      .up => size.height - bounds.bottom,
      .right => bounds.left,
      .left => size.width - bounds.right,
    };
    final vertical = offset.axis == .vertical;
    final free = vertical ? size.height - bounds.height : size.width - bounds.width;
    final delta = leading - free * alignment;
    final shift = axisDirectionIsReversed(axisDirection) ? delta : -delta;
    return .new(offset: offset.pixels + delta, rect: bounds.shift(vertical ? .new(0, shift) : .new(shift, 0)));
  }

  @override
  void showOnScreen({RenderObject? descendant, Rect? rect, Duration duration = .zero, Curve curve = Curves.ease}) {
    if (!offset.allowImplicitScrolling || !offset.hasDimensions) {
      super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve);
      return;
    }
    if (descendant == null) {
      super.showOnScreen(rect: rect, duration: duration, curve: curve);
      return;
    }
    final leading = getOffsetToReveal(descendant, 0, rect: rect);
    final trailing = getOffsetToReveal(descendant, 1, rect: rect);
    final target = offset.pixels.clamp(
      math.min(leading.offset, trailing.offset),
      math.max(leading.offset, trailing.offset),
    );
    final visible = target == leading.offset
        ? leading.rect
        : target == trailing.offset
        ? trailing.rect
        : MatrixUtils.transformRect(descendant.getTransformTo(this), rect ?? descendant.paintBounds);
    if (target != offset.pixels) offset.animateTo(target.toDouble(), duration: duration, curve: curve);
    // 副轴需要原目标才能识别正文所属区域，同时保留主轴显露后的几何。
    if (parent is _RenderAxisPort && _revealDelegate != null) {
      final inverse = Matrix4.tryInvert(descendant.getTransformTo(this));
      if (inverse != null) {
        super.showOnScreen(
          descendant: descendant,
          rect: MatrixUtils.transformRect(inverse, visible),
          duration: duration,
          curve: curve,
        );
        return;
      }
    }
    super.showOnScreen(rect: visible, duration: duration, curve: curve);
  }

  /// 拖动时新指针只命中视口。平滑滚轮只截短帧尾命中路径，让旧行退出且不逐行进入。
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (offset.blocksContentHits) {
      if (!size.contains(position)) return false;
    } else if (offset.deferWheelHover(this, position)) {
      result.add(HitTestEntry(const _WheelCursorHold()));
    } else {
      return super.hitTest(result, position: position);
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  // 仅不透明宿主认领空白区域，同时让框选、拖放能从命中点沿父链找到视口。
  @override
  bool hitTestSelf(Offset position) => acceptsEmptyHit;

  bool acceptsEmptyHit = true;

  @override
  bool dispatchSelectionPointerSignal(PointerSignalEvent event) {
    final position = offset;
    if (event is PointerScrollInertiaCancelEvent) {
      position.cancelPointerScroll();
      return true;
    }
    return event is PointerScrollEvent && position.handlePointerSignal(event);
  }

  @override
  double applySelectionAutoScrollDelta(double delta) {
    final position = offset;
    if (!position.hasDimensions) return 0;
    final target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    final applied = target - position.pixels;
    if (applied.abs() <= precisionErrorTolerance) return 0;
    position.jumpTo(target);
    return applied;
  }
}

/// 双轴视口共用一份布局，仅给每个额外方向挂接选区、拖放与定位能力。
class const ScrollAxisPort({
  required final ScrollHostPosition position,
  required final Set<PointerDeviceKind> dragDevices,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAxisPort(position, dragDevices);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderAxisPort)
      ..position = position
      ..dragDevices = dragDevices;
  }
}

class _RenderAxisPort extends RenderProxyBox with _ScrollViewportMixin {
  _RenderAxisPort(this.offset, Set<PointerDeviceKind> devices) {
    dragDevices = devices;
    acceptsEmptyHit = false;
  }

  @override
  RenderAbstractViewport? get _revealDelegate => switch (child) {
    final RenderCustomViewport host => host._revealDelegate,
    _ => null,
  };

  @override
  ScrollHostPosition offset;

  set position(ScrollHostPosition value) {
    if (offset == value) return;
    final old = offset;
    offset = value;
    _offsetChanged(old);
  }
}
