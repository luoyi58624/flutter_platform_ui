import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show MouseTrackerAnnotation;

import '../../../flutter_widgets.dart';
import '../selection/core/boundary.dart' show SelectionGeometryObserver, SelectionItemVisibility;
import 'viewports/virtual/internal/segment_index.dart';
import 'viewports/virtual/internal/render.dart' show ItemRenderBoundary, RenderVirtualItems;
import 'viewports/virtual/internal/layout.dart' show VirtualConstraints, VirtualSegment;
import 'scroll.dart' show ScrollState, ScrollLayout, ScrollInteractionPolicy;

part 'viewports/base.dart';
part 'viewports/custom.dart';
part 'viewports/single/viewport.dart';
part 'viewports/virtual/viewport.dart';

/// 选区、编辑器与拖放共用的滚动视口能力。两轴使用同一宿主，各自负责一个物理方向。
abstract interface class ScrollViewport implements RenderBox, RenderAbstractViewport {
  /// 所属滚动宿主。
  ScrollState get state;

  /// 当前端口的物理轴及其滚动方向。
  Axis get axis;
  AxisDirection get axisDirection;

  /// 绑定到视口的稳定监听通道，切换主轴时已登记的选区和拖放监听继续有效。
  Listenable get scrollOffsetListenable;

  /// 正文可滚动区域的本地矩形。
  Rect get contentViewportRect;

  /// 选区拖动期间把命中的滚轮信号交给本视口滚动。
  bool dispatchSelectionPointerSignal(PointerSignalEvent event);

  /// 已处理反向轴的逻辑增量，返回选区实际推动的距离。
  double applySelectionAutoScrollDelta(double delta);

  /// 内容区拖拽滚动认领的 pointer 种类。
  Set<PointerDeviceKind> get effectiveContentDragDevices;
}

/// 仅在断言模式下观察滚动候选与实际绘制，供工作量回归使用。
class ViewportProbe {
  static void Function(String phase)? onVisit;
  static bool visit(String phase) {
    onVisit?.call(phase);
    return true;
  }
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

/// 物理轴会交换主副角色，视口的订阅身份不跟着换。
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
  _ScrollOffsetRelay? _relay;
  SelectionGeometryObserver? _selectionObserver;
  ViewportConfig get _config;

  @override
  ScrollState get state => _config.state;

  @override
  AxisDirection get axisDirection => _config.axisDirection;

  @override
  Axis get axis => _axisOf(_config);

  Axis _axisOf(ViewportConfig config) => axisDirectionToAxis(config.axisDirection);

  @override
  Listenable get scrollOffsetListenable => _relay ??= _ScrollOffsetRelay();

  @override
  Rect get contentViewportRect => Offset.zero & size;

  @override
  Set<PointerDeviceKind> get effectiveContentDragDevices => _config.dragDevices;

  void _onScroll() => _relay?.notify();

  void _onCross() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  // State 在 build 中已改向，解绑必须用上一份配置的物理轴，不能再查询当前主轴。
  void _watch(ViewportConfig config, bool listen) {
    void bind(Axis axis, VoidCallback callback) {
      final channel = config.state.changesOf(axis);
      listen ? channel.addListener(callback) : channel.removeListener(callback);
    }

    bind(_axisOf(config), _onScroll);
    if (this is! _RenderAxisPort && config.crossAxis != null) bind(config.crossAxis!, _onCross);
  }

  void _rebind(ViewportConfig previous) {
    final before = _axisOf(previous);
    if (previous.state == state && before == axis && previous.crossAxis == _config.crossAxis) return;
    if (attached) {
      _watch(previous, false);
      _watch(_config, true);
    }
    // 偏移未变时，通知会让选区误判为滚动。
    if (_relay != null && previous.state.pixelsOf(before) != state.pixelsOf(axis)) _relay!.notify();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watch(_config, true);
    var node = parent;
    while (node != null && node is! SelectionGeometryObserver) {
      node = node.parent;
    }
    _selectionObserver = node as SelectionGeometryObserver?;
  }

  @override
  void detach() {
    _watch(_config, false);
    _selectionObserver = null;
    super.detach();
  }

  bool _syncSelection() {
    // 框选拖动中新挂载的对象要在本帧绘制前登记几何；登记改变选中样式时重新布局。
    // 观察方要读取子项尺寸并同步选中样式，放在布局回调里执行才允许这些读写。
    final observer = _selectionObserver;
    if (observer == null || !observer.isSelectionDragActive) return false;
    var changed = false;
    invokeLayoutCallback<BoxConstraints>((_) => changed = observer.selectionLayoutChanged());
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
    _relay?.dispose();
    super.dispose();
  }

  /// 自定义正文可按 Flutter 的标准协议描述被固定区遮挡后的有效窗口。
  RenderAbstractViewport? get _revealDelegate => switch (this) {
    RenderCustomViewport(_bodyRoot: final RenderAbstractViewport viewport) ||
    _RenderAxisPort(
      child: RenderCustomViewport(_bodyRoot: final RenderAbstractViewport viewport),
    ) when viewport is! ScrollViewport => viewport,
    _ => null,
  };

  /// 读屏和显露只移动目标所在的物理轴，不打断另一轴上的动画。
  void _revealAxis(Axis axis, double pixels, Duration duration, Curve curve) {
    if (!attached) return;
    if (axis == .horizontal) {
      state.scrollTo(x: pixels, duration: duration, curve: curve);
    } else {
      state.scrollTo(y: pixels, duration: duration, curve: curve);
    }
  }

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final delegate = _revealDelegate;
    if (delegate != null) {
      for (var node = target.parent; node != null && node != this; node = node.parent) {
        if (node != delegate) continue;
        final reveal = delegate.getOffsetToReveal(target, alignment, rect: rect, axis: this.axis);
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
    final vertical = this.axis == .vertical;
    final free = vertical ? size.height - bounds.height : size.width - bounds.width;
    final delta = leading - free * alignment;
    final shift = axisDirectionIsReversed(axisDirection) ? delta : -delta;
    return .new(
      offset: state.pixelsOf(this.axis) + delta,
      rect: bounds.shift(vertical ? .new(0, shift) : .new(shift, 0)),
    );
  }

  @override
  void showOnScreen({RenderObject? descendant, Rect? rect, Duration duration = .zero, Curve curve = Curves.ease}) {
    if (descendant == null || !state.allowImplicitScrolling || state.dimensionsOf(axis) == null) {
      super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve);
      return;
    }
    final target = RevealedOffset.clampOffset(
      leadingEdgeOffset: getOffsetToReveal(descendant, 0, rect: rect),
      trailingEdgeOffset: getOffsetToReveal(descendant, 1, rect: rect),
      currentOffset: state.pixelsOf(axis),
    );
    final visible =
        target?.rect ?? MatrixUtils.transformRect(descendant.getTransformTo(this), rect ?? descendant.paintBounds);
    if (target != null) _revealAxis(axis, target.offset, duration, curve);
    // 副轴需要原目标才能识别正文所属区域，同时保留主轴显露后的几何。
    final inverse = parent is _RenderAxisPort && _revealDelegate != null
        ? Matrix4.tryInvert(descendant.getTransformTo(this))
        : null;
    super.showOnScreen(
      descendant: inverse == null ? null : descendant,
      rect: inverse == null ? visible : MatrixUtils.transformRect(inverse, visible),
      duration: duration,
      curve: curve,
    );
  }

  /// 拖动时新指针只命中视口。平滑滚轮只截短帧尾命中路径，让旧行退出且不逐行进入。
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final interaction = state.interactionOn(axis);
    if (interaction == .scrollOnly) {
      if (!size.contains(position)) return false;
    } else if (state.deferWheelHover(axis, this, position)) {
      result.add(HitTestEntry(const _WheelCursorHold()));
    } else {
      final start = interaction == .tapOnly ? result.path.length : null;
      final hit = super.hitTest(result, position: position);
      // 透明正文会追加命中但返回 false，保留穿透结果，只登记新增片段。
      if (start != null && result.path.length > start) state.markTapOnly(result.path, start);
      return hit;
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  // 仅不透明宿主认领空白区域，同时让框选、拖放能从命中点沿父链找到视口。
  @override
  bool hitTestSelf(Offset position) => this is! _RenderAxisPort && _config.hitTestBehavior == .opaque;

  @override
  bool dispatchSelectionPointerSignal(PointerSignalEvent event) => attached && state.routeSignal(axis, event);

  @override
  double applySelectionAutoScrollDelta(double delta) => attached ? state.autoScroll(axis, delta) : 0;
}

/// 双轴视口共用一份布局，仅给每个额外方向挂接选区、拖放与定位能力。
class const ScrollAxisPort({required final ViewportConfig config, required super.child, super.key})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAxisPort(config);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final port = renderObject as _RenderAxisPort;
    final old = port._config;
    port._config = config;
    port._rebind(old);
  }
}

class _RenderAxisPort extends RenderProxyBox with _ScrollViewportMixin {
  _RenderAxisPort(this._config);

  @override
  ViewportConfig _config;

  @override
  Axis _axisOf(ViewportConfig config) => config.crossAxis!;

  @override
  AxisDirection get axisDirection => state.axisDirectionOf(axis) ?? (axis == .vertical ? .down : .right);
}
