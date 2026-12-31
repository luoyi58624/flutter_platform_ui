part of '../engin.dart';

extension _ScaleEvents on EventEngin {
  void _pruneScale() {
    final state = _scaleState;
    if (state != null && !state.active && state.points.isEmpty) _scaleState = null;
  }

  /// 双指捏合压制外层拖拽，但只有显式停止传播才移除外层缩放候选。
  void _startScale(PointerEvent input) {
    final state = _scaleState;
    if (state == null) return;
    final declaration = _shape;
    if (!_commitOwnedScale()) return;
    if (!_canStartScale(declaration, state)) return;
    _endDrag(input, null);
    if (!_canStartScale(declaration, state)) return;
    _release();
    if (!_canStartScale(declaration, state)) return;
    // 回调可同步移除当前宿主，截断边界以派发前的祖先为准，不能事后按缺失的下标重算。
    final listen = _event?.onScaleStart != null;
    final routes = [
      for (final id in state.points.keys)
        if (_Route.byPointer(id) case final route? when route._inScale(this))
          (route, listen ? route.hosts.sublist(route.hosts.indexOf(this) + 1) : null),
    ];
    for (final (route, _) in routes) {
      if (route._inScale(this)) route._taps?.cancelAll();
      if (!_canStartScale(declaration, state)) return;
    }
    state.active = true;
    state.scale = 1;
    state.rotation = 0;
    state.logScale = null;
    state.scaleTime = input.timeStamp;
    state.rebase();
    final details = listen ? _scaleDetails(input) : null;
    if (details != null) _invoke(_event?.onScaleStart, details, scale: state);
    final stopped = details?.propagationStopped == true;
    if (!stopped && (!identical(_scaleState, state) || !state.active || state.points.length < 2)) return;
    for (final (route, outside) in routes) {
      if (!route._closed && !route._ended) route.exclusive(this, keepScale: !stopped, outside: outside);
    }
  }

  bool _canStartScale(EventShape declaration, _ScaleState state) {
    if (!identical(_scaleState, state)) return false;
    if (_live && declaration == _shape && state.points.isNotEmpty) return true;
    for (final route in _myRoutes) {
      route._scales?.remove(this);
    }
    state.points.clear();
    _pruneScale();
    return false;
  }

  /// 被截断的更新仍需推进几何基线，避免下次回调把两段位移合并。
  int _moveScale(_ScaleState state, PointerEvent input, int stopped) {
    final (focal, local, span, angle) = state.geometry();
    final multi = state.points.length > 1;
    // 逐笔取最短角差，跨 ±π、累计转过半圈时都不应跳变。
    final turn = multi ? (angle - state.angle + math.pi) % (2 * math.pi) - math.pi : 0.0;
    if (!state.active) {
      final pan = (local - state.local0).distance > computePanSlop(input.kind, null);
      final pinch = multi && math.max((span - state.span0).abs(), turn.abs() * span) > computeScaleSlop(input.kind);
      if (input is! PointerPanZoomUpdateEvent && !pinch && !(pan && (multi || _drag == null))) return stopped;
      _startScale(input);
      if (input is! PointerPanZoomUpdateEvent || !state.active || !identical(_scaleState, state)) return stopped;
    }
    final last = state.focal, scale = state.scale, rotation = state.rotation;
    state.focal = focal;
    state.local = local;
    if (input is PointerPanZoomUpdateEvent) {
      state.scale = input.scale;
      state.rotation = input.rotation;
    } else if (multi) {
      if (span > 0 && state.span0 > 0) {
        state.scale = state.scale0 * span / state.span0;
        state.rotation += turn;
      } else {
        // 触点重合时没有有效的参考向量，分开后从当前比例继续。
        state.scale0 = scale;
        state.span0 = span;
      }
      state.angle = angle;
    }
    final elapsed = (input.timeStamp - state.scaleTime).inMicroseconds;
    state.scaleTime = input.timeStamp;
    // 直接保留最近一次有效双指采样，避免每帧另装一份带时间戳的记录。
    state.logScale = null;
    if (multi && span > 0 && elapsed > 0 && _event?.onScaleEnd != null) {
      state.logScale = math.log(state.scale / scale) * Duration.microsecondsPerSecond / elapsed;
      state.sampleFocal = focal;
      state.sampleLocal = local;
    }
    late final delta = input is PointerPanZoomUpdateEvent ? input.panDelta : focal - last;
    // 同一笔更新的两个传播标志互不影响。只在有回调时创建详情，不逐笔创建闭包。
    const scaleStop = 1, rotationStop = 2;
    final update = _event?.onScaleUpdate;
    if (stopped & scaleStop == 0 && update != null) {
      final details = _scaleDetails(input, delta: delta);
      _invoke(update, details, scale: state);
      if (details.propagationStopped) stopped |= scaleStop;
    }
    // 缩放回调可同步换绑或取消本轮手势，不能把旋转更新发给替换后的状态。
    if (stopped & rotationStop == 0 && state.active && state.rotation != rotation && identical(_scaleState, state)) {
      final rotate = _event?.onRotationUpdate;
      if (rotate != null) {
        final details = _scaleDetails(input, delta: delta);
        _invoke(rotate, details, scale: state);
        if (details.propagationStopped) stopped |= rotationStop;
      }
    }
    return stopped;
  }

  /// 只有 ScaleEnd 能阻止传播，速度为空时逐节点通知 ScaleCancel。
  bool _endScale(PointerEvent input, Offset? velocity, {bool notify = true}) {
    final state = _scaleState;
    if (state == null) return false;
    final active = state.active;
    state.active = false;
    final log = state.logScale;
    state.logScale = null;
    if (!active || !notify || velocity == null || _event?.onScaleEnd == null) {
      if (active && notify && velocity == null) _invoke(_event?.onScaleCancel, input);
      _pruneScale();
      return false;
    }
    // 仅正常松手时使用最近 80ms 内的双指对数缩放速度与焦点。
    final fresh = log != null && input.timeStamp - state.scaleTime <= const Duration(milliseconds: 80);
    if (fresh) {
      state.focal = state.sampleFocal;
      state.local = state.sampleLocal;
    }
    final details = _scaleDetails(input, velocity: velocity, logScale: fresh ? log : 0);
    _invoke(_event?.onScaleEnd, details);
    _pruneScale();
    return details.propagationStopped;
  }

  ScaleEventDetails _scaleDetails(
    PointerEvent input, {
    Offset delta = Offset.zero,
    Offset velocity = Offset.zero,
    double logScale = 0,
  }) {
    final state = _scaleState!;
    return ScaleEventDetails(
      originalEvent: input,
      globalPosition: state.focal,
      localPosition: state.local,
      delta: delta,
      localDelta: _localDelta(state.focal, delta, _matrix),
      pointerCount: state.points.length,
      scale: state.scale,
      rotation: state.rotation,
      buttons: input.buttons,
      velocity: velocity == Offset.zero ? Velocity.zero : Velocity(pixelsPerSecond: velocity),
      logScaleVelocity: logScale,
    );
  }
}

/// 一条路线只保留一份按命中顺序排列的缩放成员，触点几何由各宿主维护。
extension _RouteScales on _Route {
  /// 拖拽中第二指落下可直接升级，其他触点等跨过阈值后再确认。
  void _beginScales(List<EventEngin> path) {
    for (final host in path) {
      if (host._shape.scale && host._canTransform(down) && host._live && _allowsRaw(host) && host._belongs(this)) {
        _admitScale(host);
      }
    }
    if (_Route.count == 1) return;
    for (final host in path) {
      final points = host._scaleState?.points;
      if (points == null || points.length < 2 || !_inScale(host) || !_allowsRaw(host)) continue;
      // 两指共同命中时先保留缩放资格；不让外层单指滚动抢先跨阈，也不提前发出 ScaleStart。
      for (final id in points.keys) {
        final other = _Route.byPointer(id);
        if (other == null || !other._inScale(host) || other.hosts.lastOrNull == host) continue;
        other._drags?._blockAncestors(other.hosts.skip(other.hosts.indexOf(host) + 1));
      }
      if (host._drag != null) host._startScale(down);
    }
  }

  /// 认领失权后仍获准升级缩放的宿主补登本指针的触点。
  void _admitScale(EventEngin host) {
    if (_scales == null) {
      assert(++BenchmarkProbe.eventRouteScalesInstantiateCount > 0);
      _scales = {};
    }
    if (!_scales!.add(host)) return;
    final state = host._scaleState ??= _ScaleState(host);
    state.points[pointer] = position;
    state.rebase();
  }

  /// 最后一个触点松手时结束缩放，已起步却收不到 ScaleEnd 的祖先改收 ScaleCancel。
  void _finishScales(PointerEvent? event) {
    var stopped = false;
    late final velocity = _velocity();
    for (final host in _scales!.toList(growable: false)) {
      if (event == null) {
        _releaseScale(host);
        continue;
      }
      final state = host._scaleState;
      if (state == null || state.points.remove(pointer) == null) continue;
      if (state.points.isEmpty) {
        if (host._endScale(event, stopped ? null : velocity)) stopped = true;
      } else {
        state.rebase();
      }
    }
    _scales!.clear();
  }

  void _releaseScale(EventEngin host, {bool notify = true}) {
    final state = host._scaleState;
    if (_scales?.remove(host) != true || state == null || state.points.remove(pointer) == null) return;
    // 取消回调可能同步移动剩余触点，必须先把阈值原点移到新的局部焦点。
    if (state.points.isNotEmpty) state.rebase();
    host._endScale(last, null, notify: notify);
  }
}

/// 仅接收缩放或旋转指针的宿主持有，最后一个触点退出后释放。
final class _ScaleState {
  _ScaleState(this.host) : assert(++BenchmarkProbe.eventScaleStateInstantiateCount > 0);
  final EventEngin host;
  // 只有声明缩放的宿主才建立触点表，插入顺序确定用于旋转的首对触点。
  final points = <int, Offset>{};

  /// 触点增减只重置本段几何，保留整个会话的累计倍率和旋转。
  void rebase() {
    final (global, center, span, direction) = geometry();
    focal = global;
    local = local0 = center;
    span0 = span;
    angle = direction;
    scale0 = scale;
  }

  // 三指以上才需要第二遍求平均半径，同一帧每个触点只做一次局部坐标变换。
  late final _locals = <Offset>[];

  /// 在同一宿主局部坐标下计算平均半径和首对方向，全局焦点单独保留。
  (Offset, Offset, double, double) geometry() {
    final it = points.values.iterator..moveNext();
    var sum = it.current;
    final a = host._local(sum, host._matrix);
    if (!it.moveNext()) return (sum, a, 0, 0);
    final b = host._local(it.current, host._matrix);
    final line = b - a;
    sum += it.current;
    final n = points.length.toDouble();
    if (n == 2) return (sum / 2, (a + b) / 2, line.distance / 2, line.direction);
    final base = _locals.length;
    var center = a + b;
    while (it.moveNext()) {
      sum += it.current;
      final point = host._local(it.current, host._matrix);
      _locals.add(point);
      center += point;
    }
    center /= n;
    var span = (a - center).distance / n + (b - center).distance / n;
    for (var i = base; i < _locals.length; i++) {
      span += (_locals[i] - center).distance / n;
    }
    _locals.length = base;
    return (sum / n, center, span, line.direction);
  }

  bool active = false;
  double span0 = 0, angle = 0, scale0 = 1, scale = 1, rotation = 0;
  Offset focal = Offset.zero, local = Offset.zero, local0 = Offset.zero;
  Duration scaleTime = Duration.zero;
  double? logScale;
  late Offset sampleFocal, sampleLocal;
}
