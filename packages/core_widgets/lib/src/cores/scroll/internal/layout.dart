part of '../scroll.dart';

/// 包内布局和输入协议。消费方只持有 ScrollState 与物理轴，不持有可写位置。
@internal
extension ScrollLayout on ScrollState {
  double pixelsOf(Axis a) => _enabled(a)?.pixels ?? 0;
  FixedScrollMetrics? metricsOf(Axis a) => dimensionsOf(a) == null ? null : _metrics(_data(a));

  /// 首次添加 builder 就可能撤下旧视口，不能依赖旧配置。帧尾确认没有新视口接替再清空行程。
  void didUnmountViewport() {
    if (!_active) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _viewKey.currentContext == null) _resetViewport();
    });
  }

  /// 渲染层按物理轴长期订阅。静默布局校正不触发第二轮布局。
  Listenable changesOf(Axis a) => _data(a).changes;
  ValueListenable<bool>? activityOf(Axis a) => _enabled(a)?.active;
  bool movingOn(Axis a) => _enabled(a)?.active.value ?? false;
  bool acceptsInput(Axis a) {
    final range = dimensionsOf(a);
    return range != null &&
        _physics.allowUserScrolling &&
        (range.max > range.min ||
            _physics.alwaysScrollable ||
            _nested != null ||
            a == axis && (widget.primary == true || _refresh != null));
  }

  ScrollPhysics get effectivePhysics => _physics;
  bool get isDirectDrag => _main.motion == .drag;
  bool get isFlinging => _main.motion == .fling;
  bool get isWheeling => _main.motion == .wheel;
  bool get isDriven => _main.motion == .driven;
  int get command => _main.command;
  double get refreshGap => _gap;
  set refreshGap(double value) => _gap = value;
  bool get measuringCross => _measuringCross;
  set measuringCross(bool value) => _measuringCross = value;
  bool get allowImplicitScrolling => _implicit;
  set allowImplicitScrolling(bool value) => _implicit = value;

  /// 松手时的目标像素与后续页长比例。弹簧时间不受视口尺寸变化影响。
  ({double target, double Function() scale}) Function(double pixels, double velocity)? get snap => _snap;
  set snap(({double target, double Function() scale}) Function(double pixels, double velocity)? value) => _snap = value;

  /// 显式定位时，任何段的阅读锚都不能覆盖目标。
  bool get hasRowRequest => _cancelRow != null;

  /// 停稳通知可能同步发起更新的命令。只有本次停下主轴的代次仍有效，才可登记行请求。
  bool beginRowJump(VoidCallback cancel) {
    if (!mounted || _disposed || _begin(_main, .idle) != _main.generation) return false;
    _cancelRow = cancel;
    return true;
  }

  /// 只有当前请求可以结束占用；先交出主轴，再发布最终位移，允许监听器继续定位。
  void endRowJump(VoidCallback cancel, [double? before]) {
    if (_cancelRow != cancel) return;
    _cancelRow = null;
    if (before != null && mounted && (offset - before).abs() > precisionErrorTolerance) _moved(_main, before);
  }

  bool get preserveAnchor =>
      hasDimensions && _cancelRow == null && !outOfRange && _main.motion != .thumb && !isDriven && !_followingEnd;

  /// 混排布局会在提交范围前校正主轴，跟尾资格必须按校正前的位置判断。
  bool get followingEnd => _cancelRow == null && _followingEnd;

  /// 更正前缀或分页几何，不产生运动通知。
  void correctLayout(double delta) => _correct(_main, delta);

  /// 范围和校正一起提交；仅在最终夹断或跟随尾部后需要重选可见窗口。
  bool applyRange(
    Axis a, {
    required double viewport,
    required double max,
    double min = 0,
    double correction = 0,
    bool? followEnd,
  }) {
    final p = _enabled(a);
    if (p == null) return false;
    final next = (viewport: viewport, min: min, max: math.max(min, max));
    final changed = p.range != next;
    final follow = changed && a == axis && (followEnd ?? followingEnd);
    final clamp = p.range == null || changed && p.motion == .driven || !_physics.allowOverscroll || !p.active.value;
    final before = p.pixels + correction;
    p.range = next;
    final target = follow
        ? next.max
        : clamp
        ? _bound(p, before)
        : before;
    if (changed || target != p.pixels) {
      p.pixels = target;
      _schedule();
    }
    return target == before;
  }

  /// 页宽变化时由分页组件更新两个端点，不重启运动时钟。
  Future<void> animatePage(
    double value, {
    required Duration duration,
    required Curve curve,
    required Tween<double> trajectory,
  }) => _animate(_main, value, duration, curve, trajectory);

  void beginThumb(Axis a, VoidCallback onStop) {
    if (acceptsInput(a)) _begin(_data(a), .thumb, onStop: onStop);
  }

  void moveThumb(Axis a, double pixels) {
    if (_enabled(a) case final p? when p.motion == .thumb) _write(p, pixels);
  }

  /// 选区以真实消耗量决定是否继续向外滚动。
  double autoScroll(Axis a, double delta) {
    final p = _enabled(a);
    if (p == null || p.range == null) return 0;
    final applied = _bound(p, p.pixels + delta) - p.pixels;
    if (applied.abs() > precisionErrorTolerance) _jump(p, p.pixels + applied);
    return applied;
  }

  bool blocksContentHits(Axis a) {
    final p = _data(a);
    if (!p.blocksHits) return false;
    if (p.motion != .fling) return p.motion == .drag;
    return a == axis && _snap != null ||
        !_allowsInteraction(p.velocity, overscroll: _outside(p) ? p.pixels - _bound(p, p.pixels) : null);
  }

  bool deferWheelHover(Axis a, RenderBox viewport, Offset point) {
    final w = _data(a).wheel;
    if (w?.unwatch == null ||
        SchedulerBinding.instance.schedulerPhase != .postFrameCallbacks ||
        !viewport.size.contains(point)) {
      return false;
    }
    return w!.deferred = true;
  }

  bool routeSignal(Axis a, PointerSignalEvent event, [PointerEventDetails? details]) => _signalOn(a, event, details);
}
