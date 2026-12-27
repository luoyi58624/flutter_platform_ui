import 'dart:collection' show HashSet;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;

import '../../../../flutter_widgets.dart';
import '../../div/event/engin.dart' show EventEngin, EventInput, PointerEventDetails;
import '../../scroll/viewport.dart' show ScrollViewport;
import 'auto_scroll_config.dart' show SelectionAutoScrollConfig;

export 'auto_scroll_config.dart' show SelectionAutoScrollConfig;

const double _autoScrollEpsilon = 0.1;

/// 一个可滚动轴及其真实正文视口，不依赖文档成员或编辑器行模型。
class SelectionScrollTarget {
  SelectionScrollTarget.viewport(
    ScrollViewport viewport, {
    this.allowParentScroll = true,
    this._preserveItemWindow = false,
  }) : identity = viewport,
       _renderBox = (() => viewport),
       _viewportRect = ((_) => viewport.contentViewportRect);

  SelectionScrollTarget.controller({
    required ScrollController controller,
    required this._renderBox,
    required this._viewportRect,
    this.allowParentScroll = false,
  }) : identity = controller,
       _preserveItemWindow = false;

  final Object identity;
  final bool allowParentScroll, _preserveItemWindow;
  final RenderBox? Function() _renderBox;
  final Rect Function(RenderBox) _viewportRect;

  Listenable get scrollOffsetListenable => switch (identity) {
    ScrollViewport viewport => viewport.scrollOffsetListenable,
    _ => identity as ScrollController,
  };
  ScrollPosition? get position => switch (identity) {
    ScrollViewport viewport when viewport.attached => viewport.position,
    ScrollController controller when controller.positions.length == 1 => controller.position,
    _ => null,
  };
  Axis? get axis => position?.axis;
  AxisDirection? get axisDirection => position?.axisDirection;
  bool get isScrolling => position?.isScrollingNotifier.value ?? false;

  ({Offset localPosition, Rect viewport})? _geometryFor(Offset globalPosition) {
    final box = _renderBox();
    if (box == null || !box.attached || !box.hasSize) return null;
    final viewport = _viewportRect(box);
    if (viewport.isEmpty || !viewport.isFinite) return null;
    final localPosition = box.globalToLocal(globalPosition);
    if (!localPosition.dx.isFinite || !localPosition.dy.isFinite) return null;
    return (localPosition: localPosition, viewport: viewport);
  }

  bool _contains(Offset globalPosition) {
    final geometry = _geometryFor(globalPosition);
    return geometry != null && geometry.viewport.contains(geometry.localPosition);
  }

  double _apply(double delta) {
    final scrollPosition = position;
    if (scrollPosition == null || !scrollPosition.hasPixels || !scrollPosition.hasContentDimensions) return 0;
    if (_preserveItemWindow && scrollPosition.hasViewportDimension) {
      // 文档连续拖选每帧必须经过中间条目，避免小视口的虚拟列表尚未挂载就被跳过。
      final extent = scrollPosition.viewportDimension;
      delta = delta.clamp(-extent, extent);
    }
    if (identity case ScrollViewport viewport) return viewport.applySelectionAutoScrollDelta(delta);
    final previous = scrollPosition.pixels;
    final next = (previous + delta).clamp(scrollPosition.minScrollExtent, scrollPosition.maxScrollExtent);
    if ((next - previous).abs() <= _autoScrollEpsilon) return 0;
    scrollPosition.jumpTo(next);
    return next - previous;
  }

  bool _dispatchSignal(PointerSignalEvent event, PointerEventDetails? details) {
    if (identity case ScrollViewport viewport) {
      final handled = viewport.dispatchSelectionPointerSignal(event);
      if (handled && event is PointerScrollInertiaCancelEvent) details?.preventDefault();
      return handled;
    }
    final scrollPosition = position;
    if (scrollPosition == null || !scrollPosition.hasPixels || !scrollPosition.hasContentDimensions) return false;
    if (event is PointerScrollInertiaCancelEvent) {
      details?.preventDefault();
      scrollPosition.pointerScroll(0);
      return true;
    }
    if (event is! PointerScrollEvent) return false;
    if (!scrollPosition.physics.shouldAcceptUserOffset(scrollPosition)) return false;
    final direction = scrollPosition.axisDirection;
    final axis = axisDirectionToAxis(direction);
    final context = scrollPosition.context.notificationContext;
    final modifiers = context == null ? null : ScrollConfiguration.of(context).pointerAxisModifiers;
    final flip =
        event.kind == PointerDeviceKind.mouse &&
        (modifiers?.any(HardwareKeyboard.instance.logicalKeysPressed.contains) ?? false);
    final inputAxis = flip ? flipAxis(axis) : axis;
    final delta =
        (inputAxis == Axis.vertical ? event.scrollDelta.dy : event.scrollDelta.dx) *
        (axisDirectionIsReversed(direction) ? -1 : 1);
    if (!_canScroll(scrollPosition, delta)) return false;
    if (details != null) {
      details.preventDefault();
      scrollPosition.pointerScroll(delta);
      return true;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      if (!identical(position, scrollPosition) || !_contains(signal.position)) return;
      if (signal is PointerScrollEvent) signal.respond(allowPlatformDefault: false);
      scrollPosition.pointerScroll(delta);
    });
    return true;
  }

  static bool _canScroll(ScrollPosition position, double delta) {
    if (!position.hasPixels || !position.hasContentDimensions) return false;
    if (delta > _autoScrollEpsilon) return position.pixels < position.maxScrollExtent - _autoScrollEpsilon;
    if (delta < -_autoScrollEpsilon) return position.pixels > position.minScrollExtent + _autoScrollEpsilon;
    return false;
  }
}

/// 公共会话向滚动驱动提供状态、目标和布局后的范围同步。
abstract interface class SelectionAutoScrollHost {
  /// 当前是否有仍然有效的选择拖动。
  bool get isSelectionDragActive;

  /// 每轴按内层到祖先排列的目标，内容端决定允许参与的滚动范围。
  List<SelectionScrollTarget> get autoScrollTargets;

  /// 当前输入方式和场景对应的滚动参数。
  SelectionAutoScrollConfig get autoScrollConfig;

  /// 使用宿主生命周期创建 Ticker。
  Ticker createAutoScrollTicker(TickerCallback onTick);

  /// 滚动布局完成后，按最新指针位置重新命中并更新选区。
  void syncSelectionAfterScrollDelta();
}

typedef _SelectionScrollStep = ({SelectionScrollTarget target, double frameDelta});

/// 文档、编辑器和框选共用的边缘滚动驱动及拖动滚动监听。
class SelectionAutoScrollController(final SelectionAutoScrollHost _host) {
  Set<Listenable> _listenedTargets = HashSet.identity();
  List<SelectionScrollTarget> _targets = const [];
  Offset? _lastDragGlobalPosition;
  Ticker? _ticker;
  Duration? _lastAutoScrollTick;
  bool _applying = false;
  bool _activateAutoScroll = true;
  bool _suspended = false;
  bool _disposed = false;
  bool _syncScheduled = false;
  int _generation = 0;

  /// 最新全局指针位置，暂停期间保留供同一会话恢复。
  Offset? get lastDragGlobalPosition => _lastDragGlobalPosition;

  /// 指针当前是否能驱动边缘滚动；到达滚动边界时返回 false。
  bool canScrollForDrag(Offset globalPosition) => _scrollSteps(globalPosition).isNotEmpty;

  /// 更新位置和目标；禁止边缘滚动时仍监听手动滚动以保持选区跟随。
  void updateForDrag(Offset globalPosition, {bool activateAutoScroll = true}) {
    if (_disposed) return;
    _lastDragGlobalPosition = globalPosition;
    _activateAutoScroll = activateAutoScroll;
    if (_suspended) return;
    if (!_host.isSelectionDragActive) {
      stop();
      return;
    }
    syncDragScrollViewports();
    if (!activateAutoScroll || _scrollSteps(globalPosition).isEmpty) {
      stop();
      return;
    }
    final ticker = _ticker ??= _host.createAutoScrollTicker(_handleAutoScrollTick);
    if (!ticker.isActive) {
      _lastAutoScrollTick = Duration.zero;
      ticker.start();
    }
  }

  /// 更新稳定监听通道，内容重建或 ScrollPosition 换绑无需重建滚动驱动。
  void syncDragScrollViewports() {
    if (_disposed || _suspended || !_host.isSelectionDragActive) return;
    final next = Map<Object, SelectionScrollTarget>.identity();
    for (final target in _host.autoScrollTargets) {
      next.putIfAbsent(target.identity, () => target);
    }
    _targets = next.values.toList(growable: false);
    final listeners = HashSet<Listenable>.identity()..addAll(_targets.map((t) => t.scrollOffsetListenable));
    for (final target in _listenedTargets.difference(listeners)) {
      target.removeListener(_handleDragScrollOffsetChanged);
    }
    for (final target in listeners.difference(_listenedTargets)) {
      target.addListener(_handleDragScrollOffsetChanged);
    }
    _listenedTargets = listeners;
  }

  /// 把拖动中的滚轮信号交给真实命中的滚动目标。
  bool dispatchPointerSignalToDragViewport(PointerSignalEvent event) {
    if (_disposed || _suspended || !_host.isSelectionDragActive) return false;
    // 选区只兜底未消费的整笔信号。已接管的视图由 binding 统一应答，不能再交给 SDK 仲裁。
    final owned = EventEngin.ownsView(event.viewId);
    final details = owned ? EventInput.activeSignal(event) : null;
    if (owned && (details == null || details.defaultPrevented || details.remainingDelta != details.delta)) return false;
    syncDragScrollViewports();
    for (final target in _targets) {
      if (!target._contains(event.position)) continue;
      if (!target._dispatchSignal(event, details)) continue;
      _lastDragGlobalPosition = event.position;
      return true;
    }
    return false;
  }

  /// 仅暂停边缘驱动；当前拖动的手动滚动监听与待同步几何仍保留。
  void stop() {
    _ticker?.stop();
    _lastAutoScrollTick = null;
  }

  /// 结束本次滚动交互，同时释放监听、缓存并使旧布局回调失效。
  void cancel() {
    if (_disposed) return;
    _invalidatePendingSync();
    stop();
    _clearTargets();
    _lastDragGlobalPosition = null;
  }

  /// 同一内容绑定暂时离树：暂停几何依赖，保留最新位置和滚动策略。
  void detach() {
    if (_disposed || _suspended) return;
    _suspended = true;
    _invalidatePendingSync();
    stop();
    _clearTargets();
  }

  /// 同一绑定重新挂载后，仅恢复尚未结束的拖动。
  void attach() {
    if (_disposed || !_suspended) return;
    _suspended = false;
    final position = _lastDragGlobalPosition;
    if (!_host.isSelectionDragActive || position == null) return;
    updateForDrag(position, activateAutoScroll: _activateAutoScroll);
    // attach 时可能尚无有效尺寸，布局后再让会话查询和同步。
    _scheduleSelectionSync();
  }

  /// 完整释放驱动，重复调用不会再触及已销毁宿主。
  void dispose() {
    if (_disposed) return;
    cancel();
    _disposed = true;
    _ticker?.dispose();
    _ticker = null;
  }

  void _clearTargets() {
    for (final listenable in _listenedTargets) {
      listenable.removeListener(_handleDragScrollOffsetChanged);
    }
    _listenedTargets.clear();
    _targets = const [];
  }

  void _invalidatePendingSync() {
    _generation++;
    _syncScheduled = false;
  }

  void _handleDragScrollOffsetChanged() {
    if (_applying || _disposed || _suspended || !_host.isSelectionDragActive) return;
    _scheduleSelectionSync();
  }

  void _scheduleSelectionSync() {
    if (_disposed || _suspended || !_host.isSelectionDragActive || _syncScheduled) return;
    _syncScheduled = true;
    final generation = _generation;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_disposed || _suspended || generation != _generation) return;
      _syncScheduled = false;
      if (!_host.isSelectionDragActive) return;
      syncDragScrollViewports();
      _host.syncSelectionAfterScrollDelta();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _handleAutoScrollTick(Duration elapsed) {
    final lastTick = _lastAutoScrollTick;
    _lastAutoScrollTick = elapsed;
    if (lastTick == null || _disposed || _suspended) return;
    final globalPosition = _lastDragGlobalPosition;
    if (!_host.isSelectionDragActive || globalPosition == null) {
      cancel();
      return;
    }
    // 长帧只按至多 50ms 积分，避免一次阻塞放大为跨越大量新行的跳跃，
    // 再反过来增加下一帧布局负担。时间戳仍推进到当前帧，不补算被丢弃的间隔；
    // 正常 60/120Hz 帧保持原有速度曲线。
    final seconds = ((elapsed - lastTick).inMicroseconds / Duration.microsecondsPerSecond).clamp(0.0, 0.05);
    if (seconds <= 0) return;
    final steps = _scrollSteps(globalPosition);
    if (steps.isEmpty) {
      stop();
      return;
    }
    final generation = _generation;
    var moved = false;
    _applying = true;
    try {
      for (final step in steps) {
        if (_disposed || _suspended || generation != _generation) return;
        final applied = step.target._apply(step.frameDelta * seconds * SelectionAutoScrollMath.frameRate);
        moved = moved || applied.abs() > _autoScrollEpsilon;
      }
    } finally {
      _applying = false;
    }
    if (_disposed || _suspended || generation != _generation) return;
    if (moved) {
      _scheduleSelectionSync();
    } else {
      stop();
    }
  }

  List<_SelectionScrollStep> _scrollSteps(Offset globalPosition) {
    final resolved = <Axis>{};
    final result = <_SelectionScrollStep>[];
    final config = _host.autoScrollConfig;
    for (final target in _targets) {
      final position = target.position;
      if (position == null || !position.hasPixels || !position.hasContentDimensions) continue;
      final direction = position.axisDirection;
      final axis = axisDirectionToAxis(direction);
      if (resolved.contains(axis)) continue;
      final geometry = target._geometryFor(globalPosition);
      if (geometry == null) continue;
      final bounds = geometry.viewport;
      final main = axis == Axis.vertical
          ? geometry.localPosition.dy - bounds.top
          : geometry.localPosition.dx - bounds.left;
      final extent = axis == Axis.vertical ? bounds.height : bounds.width;
      final depth = SelectionAutoScrollMath.edgeDepth(main, 0, extent, config.beltExtentFor(axis));
      final visualDelta = SelectionAutoScrollMath.frameDelta(depth, config, epsilon: _autoScrollEpsilon);
      final delta = axisDirectionIsReversed(direction) ? -visualDelta : visualDelta;
      if (delta.abs() <= _autoScrollEpsilon) continue;
      if (SelectionScrollTarget._canScroll(position, delta)) {
        resolved.add(axis);
        result.add((target: target, frameDelta: delta));
      } else if (!target.allowParentScroll) {
        resolved.add(axis);
      }
    }
    return result;
  }

  /// 沿父链收集 Scroll 视口，供内容端组装允许参与的目标。
  static List<ScrollViewport> scrollAncestorsOf(RenderObject? node) {
    final result = <ScrollViewport>[];
    final seen = HashSet<ScrollViewport>.identity();
    for (var current = node; current != null; current = current.parent) {
      if (current is ScrollViewport && seen.add(current)) result.add(current);
    }
    return result;
  }
}

/// 文档、编辑器和对象框选共用的滚动数学，不依赖参与者、RenderObject 或 ticker。
abstract final class SelectionAutoScrollMath {
  /// 配置中的每帧距离以 60Hz 为基准，宿主按实际帧间隔换算。
  static const double frameRate = 60.0;

  /// 指针越过边缘感应带的有符号深度；起边为负，末边为正，中间为零。
  static double edgeDepth(double point, double start, double end, double beltExtent) {
    final extent = math.max(end - start, 0.0);
    if (extent == 0.0 || beltExtent < 0.0) return 0.0;
    // 感应带为零时，只有越过视口边缘才产生位移。
    if (beltExtent == 0.0) return point - point.clamp(start, end);
    final belt = math.min(beltExtent, extent / 2.0);
    final local = point - start;
    if (local < belt) return local - belt;
    // 尾端还需让命中的最后一个逻辑像素进入视口。
    return local > extent - belt ? local + belt + 1 - extent : 0;
  }

  /// 将深度映射为有起步下限的二次加速距离；epsilon 由宿主的边界容差决定。
  static double frameDelta(double depth, SelectionAutoScrollConfig config, {double epsilon = 0.0}) {
    final magnitude = depth.abs();
    if (magnitude <= epsilon) return 0.0;
    final t = (magnitude / math.max(config.speedRampExtent, 1.0)).clamp(0.0, 1.0);
    final min = math.min(config.minFrameDelta, config.maxFrameDelta);
    return depth.sign * (min + (config.maxFrameDelta - min) * t * t);
  }
}
