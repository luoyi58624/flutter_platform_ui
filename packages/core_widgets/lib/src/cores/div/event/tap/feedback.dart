part of '../engin.dart';

typedef _AcceptTap = bool Function(PointerDownEvent down, PointerUpEvent up);

/// 滑行中按停：只有手势结算能放行，不能因为用户在屏幕上停留就自动点亮正文。
final class _Prepress(this.route, this.boundary, this.accepts) {
  final _Route route;
  final EventEngin boundary;
  final _AcceptTap? accepts;
  List<HitTestEntry>? focus;
  late final int end = route.hosts.indexOf(boundary);

  /// 轻扫、长按或原视口失效时只撤销本层以下的候选，不取消同一路线上的祖先。
  void settle(PointerUpEvent up) {
    final down = route.down as PointerDownEvent;
    if (boundary._belongs(route) && (accepts?.call(down, up) ?? true)) return _applyFocus(down);
    for (final host in route.hosts) {
      if (route._closed) return;
      if (host._pressState?.pending != this) continue;
      route._taps?.cancel(host);
      if (!route._closed && host._pressState?.pending == this) host._release();
    }
  }

  /// TapUp 仍然可以放弃点击。只在整条路线确认后，按原始顺序向仍在树上的目标传递焦点。
  void _applyFocus(PointerDownEvent down) {
    final entries = focus;
    if (entries == null) return;
    for (final entry in entries) {
      if (route._closed || route._owner != null) return;
      final box = entry.target as RenderBox;
      if (!box.attached) continue;
      final host = box as EventInputHost;
      final input = host.eventInput;
      if (input != null && (!input._belongs(route) || route._taps?._slot(input)?.active == false)) continue;
      host.focusOnDown(down, entry);
    }
  }
}

/// 指针是否仍按住、是否在等滚动判定、是否已经显示，分别记录。
final class _PressState {
  _PressState() : assert(++BenchmarkProbe.eventPressStateInstantiateCount > 0);

  int? pointer;
  bool shown = false;
  bool animated = false;
  _Prepress? pending;
  Timer? hold;
}

extension _PressFeedback on EventEngin {
  /// 压下立即生效；只推迟视觉反馈，不推迟原始输入、TapDown 或长按识别。
  void _press(_Route route, int index) {
    if (_pressed != null) return;
    final state = _pressState ??= _PressState();
    state.hold?.cancel();
    state.hold = null;
    state.animated = false;
    state.pointer = route.pointer;
    if (route.down.kind == .touch && route._directPress != _render) {
      final pending = route._prepress;
      if (pending != null && index < pending.end) {
        // 只有点击监听、没有样式的节点也要在 TapUp 回调全部结束后清账。
        route._feedback = true;
        state.pending = pending;
        // 上一次轻点可能还在显示，不能让它延续到本次起滑。
        _show(false);
        return;
      }
      _show(true);
      if (_pressState != state || state.pointer != route.pointer || route._closed) return;
      // 有过渡时由样式时间线保证可见进度。离散样式没有进度，只保留最短可见时间。
      if (_render case EventInputHost(animatingPress: true)) {
        state.animated = true;
        return;
      }
      state.hold = Timer(kPressTimeout, () {
        if (state.pointer == null) _show(false);
      });
      return;
    }
    _show(true);
  }

  /// 等待中的有效轻点同栈进入和退出。取消不合成反馈，也不保护尚未播完的进入动画。
  void _release({bool tapped = false}) {
    final state = _pressState;
    if (state == null || state.pointer == null) return;
    state.pointer = null;
    final pulse = tapped && state.pending != null;
    state.pending = null;
    if (pulse) {
      _show(true);
      if (_pressState != state || state.pointer != null) return;
      if (_render case EventInputHost(animatingPress: true)) {
        state.animated = true;
      } else {
        state.hold = Timer(const .new(milliseconds: 64), () => _show(false));
      }
    }
    if (tapped && state.shown && state.animated && _keyboard?.held?.isNotEmpty != true) {
      (_render as EventInputHost).completeTouchPress();
    }
    if (tapped && state.shown && state.hold?.isActive == true) {
      EventEngin._retaining.add(this);
    } else {
      _show(false);
    }
  }

  /// 只有松手后仍可见的节点才需跨路线登记。先完成清理，再通知可能重入的宿主。
  void _show(bool value) {
    final state = _pressState;
    if (state == null) return;
    final changed = state.shown != value;
    state.shown = value;
    if (!value && state.pointer == null) {
      state.hold?.cancel();
      _pressState = null;
      _settle();
    }
    if (changed) onTapChanged?.call(pressVisible);
  }
}

extension _RouteFeedback on _Route {
  /// 配对抬起后只剩预按压和纯样式。点击已被取消的节点不能因收到 TapUp 补亮。
  void _finishFeedback({bool tapped = false}) {
    if (tapped && _prepress != null) _prepress!.settle(last as PointerUpEvent);
    if (!_feedback) return;
    for (final host in hosts) {
      if (_closed) return;
      if (host._pressed != pointer) continue;
      final eligible = _taps?._slot(host)?.active ?? !host._shape.gesture;
      host._release(tapped: tapped && eligible && host._live);
    }
  }
}
