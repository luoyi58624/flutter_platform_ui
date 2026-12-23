part of 'dispatcher.dart';

/// 同一触点移动派生的缩放、旋转分别控制本次更新的传播。
typedef _ScaleStops = ({bool scale, bool rotation});

extension _ScaleEvents on EventDispatcher {
  _ScaleState _ensureScale() => _scaleState ??= _ScaleState(this);

  void _pruneScale() {
    final state = _scaleState;
    if (state != null && !state.active && state.points.isEmpty) _scaleState = null;
  }

  /// 触点的焦点、平均半径与前两指连线角度。
  (Offset, double, double) _touchGeometry() {
    final state = _scaleState!;
    final points = state.points.values.toList();
    final focal = points.fold(Offset.zero, (sum, point) => sum + point) / points.length.toDouble();
    final span = points.fold(0.0, (sum, point) => sum + (point - focal).distance) / points.length;
    return (focal, span, points.length < 2 ? 0 : (points[1] - points[0]).direction);
  }

  /// 触点增减时重定基线，缩放与旋转从当前累计值续算。
  void _rebase() {
    final state = _scaleState!;
    final (focal, span, angle) = _touchGeometry();
    state.focal = state.focal0 = focal;
    state.span0 = span;
    state.angle0 = angle;
    state.scale0 = state.scale;
    state.rotation0 = state.rotation;
  }

  /// 双指捏合压制外层拖拽，但只有显式停止传播才移除外层缩放候选。
  void _startScale(PointerEvent input) {
    final state = _scaleState;
    if (state == null) return;
    final declaration = _shape;
    if (!_canStartOwnedScale() || !_commitOwnedScale()) return;
    if (!_canStartScale(declaration, state)) return;
    _endDrag(input, null);
    if (!_canStartScale(declaration, state)) return;
    _release();
    if (!_canStartScale(declaration, state)) return;
    // 回调可同步移除当前宿主，截断边界以派发前的祖先为准，不能事后按缺失的下标重算。
    final listen = _event?.onScaleStart != null;
    final routes = [
      for (final route in EventDispatcher._routes.values)
        if (route._inScale(this)) (route, listen ? route.hosts.sublist(route.hosts.indexOf(this) + 1) : null),
    ];
    for (final (route, _) in routes) {
      if (!route._inScale(this)) continue;
      route.claim();
      if (!_canStartScale(declaration, state)) return;
      if (route._inScale(this)) route._taps?.cancelAll();
      if (!_canStartScale(declaration, state)) return;
    }
    state.active = true;
    state.scale = 1;
    state.rotation = 0;
    state.logScale = null;
    state.scaleTime = input.timeStamp;
    _rebase();
    final details = _scaleDetails(input);
    _invoke(_event?.onScaleStart, details, scale: state);
    final pinch = _live && identical(_scaleState, state) && state.active && state.points.length > 1;
    if (details.propagationStopped || pinch) {
      for (final (route, outside) in routes) {
        if (route._closed || route._ended || route._rejected) continue;
        route.exclusive(this, keepScale: !details.propagationStopped, outside: outside);
      }
    }
  }

  bool _canStartScale(EventShape declaration, _ScaleState state) {
    if (!identical(_scaleState, state)) return false;
    if (_live && declaration == _shape && state.points.isNotEmpty) return true;
    for (final route in _myRoutes) {
      route._scales?.members.remove(this);
    }
    state.points.clear();
    _pruneScale();
    return false;
  }

  /// 被截断的更新仍需推进几何基线，避免下次回调把两段位移合并。
  _ScaleStops _moveScale(PointerEvent input, _ScaleStops stopped) {
    final state = _scaleState;
    if (state == null || state.points.isEmpty) return stopped;
    final (focal, span, angle) = _touchGeometry();
    if (!state.active) {
      final kind = input.kind;
      final moved = (focal - state.focal0).distance;
      // 纯旋转不会改变焦点或跨度，以触点沿圆周的位移判断起手。
      final turned = ((angle - state.angle0 + math.pi) % (2 * math.pi) - math.pi).abs() * span;
      if (input is PointerPanZoomUpdateEvent ||
          (state.points.length == 1
              ? _drag == null && moved > computePanSlop(kind, null)
              : (span - state.span0).abs() > computeScaleSlop(kind) ||
                    turned > computeScaleSlop(kind) ||
                    moved > computePanSlop(kind, null))) {
        _startScale(input);
      }
      return stopped;
    }
    final (last, scale, rotation) = (state.focal, state.scale, state.rotation);
    state.focal = focal;
    if (input is PointerPanZoomUpdateEvent) {
      state.scale = input.scale;
      state.rotation = input.rotation;
    } else if (state.points.length > 1) {
      state.scale = state.scale0 * (state.span0 > 0 ? span / state.span0 : 1);
      // 取最短角差，跨越 ±π 时保持连续。
      state.rotation = state.rotation0 + (angle - state.angle0 + math.pi) % (2 * math.pi) - math.pi;
    }
    final elapsed = (input.timeStamp - state.scaleTime).inMicroseconds / Duration.microsecondsPerSecond;
    state.scaleTime = input.timeStamp;
    state.logScale = state.points.length > 1 && span > 0 && elapsed > 0
        ? (input.timeStamp, math.log(state.scale / scale) / elapsed, focal)
        : null;
    var scaleStopped = stopped.scale;
    var rotationStopped = stopped.rotation;
    if (!scaleStopped && _event?.onScaleUpdate != null) {
      final details = _scaleDetails(input, delta: state.focal - last);
      _invoke(_event?.onScaleUpdate, details, scale: state);
      scaleStopped = details.propagationStopped;
    }
    if (!rotationStopped &&
        identical(_scaleState, state) &&
        state.active &&
        state.rotation != rotation &&
        _event?.onRotationUpdate != null) {
      final details = _scaleDetails(input, delta: state.focal - last);
      _invoke(_event?.onRotationUpdate, details, scale: state);
      rotationStopped = details.propagationStopped;
    }
    return (scale: scaleStopped, rotation: rotationStopped);
  }

  /// 只有 ScaleEnd 能阻止传播，速度为空时逐节点通知 ScaleCancel。
  bool _endScale(PointerEvent input, Offset? velocity, {bool notify = true}) {
    final state = _scaleState;
    if (state == null) return false;
    final active = state.active;
    state.active = false;
    final log = state.logScale;
    state.logScale = null;
    if (!active || !notify) {
      _pruneScale();
      return false;
    }
    if (velocity == null) {
      _call(_event?.onScaleCancel, input);
      _pruneScale();
      return false;
    }
    // 仅正常松手时使用最近 80ms 内的双指对数缩放速度与焦点。
    final fresh = log != null && input.timeStamp - log.$1 <= const Duration(milliseconds: 80);
    if (fresh) state.focal = log.$3;
    final details = _scaleDetails(input, velocity: velocity, logScale: fresh ? log.$2 : 0);
    _invoke(_event?.onScaleEnd, details);
    _pruneScale();
    return details.propagationStopped;
  }

  ElScaleEventDetails _scaleDetails(
    PointerEvent input, {
    Offset delta = Offset.zero,
    Offset velocity = Offset.zero,
    double logScale = 0,
  }) {
    final state = _scaleState!;
    return ElScaleEventDetails(
      originalEvent: input,
      globalPosition: state.focal,
      localPosition: _local(state.focal),
      delta: delta,
      localDelta: _localDelta(state.focal, delta),
      pointerCount: state.points.length,
      scale: state.scale,
      rotation: state.rotation,
      buttons: input.buttons,
      velocity: Velocity(pixelsPerSecond: velocity),
      logScaleVelocity: logScale,
    );
  }
}

/// 一条路线上参与缩放的宿主：登记与撤回本指针的触点，几何与阶段由宿主的缩放状态累计。
///
/// 路线上有宿主声明缩放或旋转时才创建。
final class _RouteScales {
  _RouteScales(this.route) {
    assert(() {
      BenchmarkProbe.eventRouteScalesInstantiateCount++;
      return true;
    }());
  }

  final _Route route;

  /// 把本指针计入触点的宿主，由内向外。
  var members = <EventDispatcher>[];

  /// 仍有宿主持有本指针的触点。
  bool get engaged => members.isNotEmpty;

  /// 登记按下的触点；凑齐双指的宿主预留这些指针，拖拽中落下第二指时直接转入缩放。
  void begin(List<EventDispatcher> hosts) {
    members = hosts;
    for (final host in hosts.toList()) {
      if (!members.contains(host)) continue;
      host._ensureScale().points[route.pointer] = route.position;
      host._rebase();
      if (host._drag != null && (host._scaleState?.points.length ?? 0) > 1) host._startScale(route.down);
      if (host._scaling) route.claim();
      final points = host._scaleState?.points;
      if (points != null && points.length > 1) {
        // 双指先保留仍有效的触点，避免慢捏合被外层滚动抢走；越过缩放阈值才发 Start、取消点击。
        final routes = points.keys.map((pointer) => EventDispatcher._routes[pointer]).toList();
        if (routes.any(
          (other) => other == null || other._rejected || other._closed || other._ended || !other._inScale(host),
        )) {
          continue;
        }
        for (final other in routes) {
          if (!host._live || !other!._inScale(host)) break;
          other.claim();
        }
      }
    }
  }

  /// 认领失权后仍获准升级缩放的宿主补登本指针的触点。
  void admit(EventDispatcher host) {
    if (members.contains(host)) return;
    members.add(host);
    host._ensureScale().points[route.pointer] = route.position;
    host._rebase();
  }

  /// 沿命中顺序传递两个更新阶段各自的停止标记。
  _ScaleStops move(EventDispatcher host, PointerEvent event, _ScaleStops stopped) {
    final points = host._scaleState?.points;
    if (points == null) return stopped;
    points[route.pointer] = route.position;
    return host._moveScale(event, stopped);
  }

  /// 最后一个触点松手时结束缩放，已起步却收不到 ScaleEnd 的祖先改收 ScaleCancel。
  void end(PointerEvent event) {
    var stopped = false;
    late final velocity = route._velocity();
    for (final host in members.toList()) {
      final points = host._scaleState?.points;
      if (points?.remove(route.pointer) == null) continue;
      if (points!.isEmpty) {
        if (host._endScale(event, stopped ? null : velocity)) stopped = true;
      } else {
        host._rebase();
      }
    }
    members = [];
  }

  /// 取消通知只取决于节点自身是否已经起步。
  void cancel() {
    for (final host in members.toList()) {
      release(host);
    }
  }

  void release(EventDispatcher host, {bool notify = true}) {
    if (!members.remove(host) || host._scaleState?.points.remove(route.pointer) == null) return;
    host._endScale(route.last, null, notify: notify);
  }
}

/// 仅接收缩放或旋转指针的宿主持有，最后一个触点退出后释放。
final class _ScaleState {
  _ScaleState(this.host) {
    assert(() {
      BenchmarkProbe.eventScaleStateInstantiateCount++;
      return true;
    }());
  }
  final EventDispatcher host;
  final points = <int, Offset>{};
  bool active = false;
  double span0 = 0, angle0 = 0, scale0 = 1, rotation0 = 0, scale = 1, rotation = 0;
  Offset focal = Offset.zero, focal0 = Offset.zero;
  Duration scaleTime = Duration.zero;
  (Duration, double, Offset)? logScale;
}
