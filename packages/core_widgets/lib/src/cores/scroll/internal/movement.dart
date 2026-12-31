part of '../scroll.dart';

/// 互斥写入来源。拖动转入惯性时活动信号保持连续。
enum _Motion { idle, drag, fling, driven, wheel, thumb }

/// State 内的物理轴数据。只保存值，不持有宿主、分派命令或执行布局。
final class _ScrollData(final Axis axis) {
  late AxisDirection direction;
  _Dimensions? range;
  double pixels = 0, velocity = 0;
  // 只记录本次甩动和被当前手指打断的上一次甩动，不复用连续甩动的瞬时动量。
  double launchSpeed = 0, interruptedSpeed = 0;
  int generation = 0, command = 0;
  // 触摸收尾只认这一次回弹的代次；回调同步接管时 generation 会继续前进。
  int resumed = -1;
  int get touchGeneration => generation == resumed ? generation - 1 : generation;
  _Motion motion = .idle;
  bool blocksHits = false, instant = false, dispatching = false;
  final active = ValueNotifier(false);
  final changes = ValueNotifier(0);
  Ticker? ticker;
  Completer<void>? completion;
  VoidCallback? unlock;
  NestedScrollChain? chain;
  _Stretch? stretch;
  _WheelData? wheel;
  double? layoutStart, from;
  ScrollDirection? user;
  (AxisDirection, _Dimensions?, double)? reported;
}

/// 热路径只按真实物理轴读写，位置不会在主轴换向时重绑给另一条轴。
extension _Movement on ScrollState {
  bool get _followingEnd => widget.pinToEnd && hasDimensions && offset >= maxScrollExtent - precisionErrorTolerance;
  double _sign(_ScrollData p) => axisDirectionIsReversed(p.direction) ? -1 : 1;
  double _bound(_ScrollData p, double value) => value.clamp(p.range?.min ?? 0.0, p.range?.max ?? 0.0).toDouble();
  bool _outside(_ScrollData p) => p.pixels != _bound(p, p.pixels);
  FixedScrollMetrics _metrics(_ScrollData p) => .new(
    minScrollExtent: p.range?.min ?? 0,
    maxScrollExtent: p.range?.max ?? 0,
    pixels: p.pixels,
    viewportDimension: p.range?.viewport ?? 0,
    axisDirection: p.direction,
    devicePixelRatio: _ratio,
  );

  void _correct(_ScrollData p, double delta) {
    if (delta == 0) return;
    p.pixels += delta;
    _schedule();
  }

  /// 所有真实位移的唯一写入口；返回未被消耗的部分。
  double _write(_ScrollData p, double target, {bool bounce = false}) {
    if (!target.isFinite || !mounted || _disposed) return 0;
    final value = bounce || p.range == null ? target : _bound(p, target);
    final before = p.pixels;
    if (value != before) {
      p.pixels = value;
      _moved(p, before);
    }
    return target - value;
  }

  /// 先交出旧活动的全部资源再调用释放回调。重入后的新代次不能被旧时钟结束。
  int _begin(_ScrollData p, _Motion motion, {VoidCallback? onStop, bool keepChain = false, bool instant = false}) {
    p.layoutStart = null;
    if (p == _main) _cancelRow?.call();
    final id = ++p.generation;
    final unlock = p.unlock;
    final chain = keepChain ? null : p.chain;
    if (!keepChain) p.chain = null;
    p.unlock = onStop;
    p.ticker?.dispose();
    p.ticker = null;
    p.completion?.complete();
    p.completion = null;
    p.velocity = 0;
    if (p.motion == .drag) p.stretch?.release();
    if (motion == .driven) {
      p.command++;
      p.blocksHits = false;
    }
    if (p.motion == .wheel && (motion != .wheel || instant)) {
      _releaseWheel(p.axis, expiredOnly: true);
      _clearWheel(p);
    }
    p.motion = motion;
    p.instant = instant;
    unlock?.call();
    chain?.end();
    if (id == p.generation && !_disposed && p.active.value != (motion != .idle)) {
      p.active.value = motion != .idle;
      _publish(activityOnly: true);
    }
    return id;
  }

  void _jump(_ScrollData p, double value, [_Motion motion = .driven]) {
    if (_disposed || !value.isFinite) return;
    final id = _begin(p, motion, instant: true);
    if (id == p.generation) _write(p, value);
    if (id == p.generation) _begin(p, .idle);
  }

  Future<void> _animate(_ScrollData p, double value, Duration duration, Curve curve, [Tween<double>? trajectory]) {
    if (_disposed || !value.isFinite) return .value();
    if (p.range != null) value = _bound(p, value);
    if (value == p.pixels) {
      if (p.motion != .idle || p == _main && _cancelRow != null) _begin(p, .idle);
      return .value();
    }
    if (duration <= .zero) {
      _jump(p, value);
      return .value();
    }
    final id = _begin(p, .driven);
    if (id != p.generation) return .value();
    final done = p.completion = Completer<void>();
    final from = p.pixels;
    trajectory
      ?..begin = from
      ..end = value;
    p.ticker = createTicker((elapsed) {
      final t = (elapsed.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);
      final progress = curve.transform(t);
      final target = trajectory?.transform(progress) ?? from + (value - from) * progress;
      if (id != p.generation) return;
      _write(p, target, bounce: _outside(p) && _physics.allowOverscroll);
      if (id == p.generation && t == 1) _settle(p, 0);
    })..start();
    return done.future;
  }

  /// 在宿主已匹配的正文或联动装饰窗口内显露目标，不打断手势。
  Future<void> _reveal(
    _ScrollData p,
    RenderAbstractViewport view,
    RenderObject target,
    double? alignment,
    Duration duration,
    Curve curve,
  ) {
    RevealedOffset at(double edge) => view.getOffsetToReveal(target, edge, axis: p.axis);
    final goal = alignment != null
        ? at(alignment)
        : RevealedOffset.clampOffset(leadingEdgeOffset: at(0), trailingEdgeOffset: at(1), currentOffset: p.pixels);
    if (goal != null) return _animate(p, goal.offset, duration, curve);
    if (p.motion == .driven || p == _main && _cancelRow != null) _begin(p, .idle);
    return .value();
  }

  void _releaseData(_ScrollData? p) {
    if (p == null) return;
    _begin(p, .idle);
    p.stretch?.dispose();
    _releaseDevice(p.wheel);
    p.active.dispose();
    p.changes.dispose();
  }
}
