part of '../engin.dart';

/// 只在触摸真的进入时索引命中片段。鼠标重命中和几何查询不扫描路径。
final class _TapGuard(
  final Iterable<HitTestTarget> hits, [
  final bool Function(PointerDownEvent, PointerUpEvent)? accepts,
]) {
  late final body = Set<HitTestTarget>.identity()..addAll(hits);
}

/// 滑行中按停：每个实际接管的视口只约束自己的正文，不因停留而自动点亮。
final class _Prepress(this.route) {
  final _Route route;
  final guards = <Object?, (EventEngin, _TapGuard)>{};
  HitTestEntry? focus;
  bool covers(HitTestTarget target) => guards.values.any((g) => g.$2.body.contains(target));

  /// 按真实命中撤销候选，包含按下后重建才加入的监听，不依赖是否有视觉反馈。
  void settle(PointerUpEvent up) {
    final down = route.down as PointerDownEvent;
    for (final (owner, guard) in guards.values) {
      if (owner._belongs(route) && (guard.accepts?.call(down, up) ?? true)) continue;
      if (guard.body.contains(focus?.target)) focus = null;
      for (final host in route.hosts) {
        if (route._closed) return;
        if (!guard.body.contains(host._render)) continue;
        route._taps?.cancel(host);
        if (!route._closed && host._pressed == route.pointer) host._release();
      }
    }
    // TapUp 也能放弃点击，确认后才把焦点交给仍在树上的最深目标。
    final entry = focus;
    if (entry == null || route._closed || !(entry.target as RenderBox).attached) return;
    final host = entry.target as EventInputHost;
    final input = host.eventInput;
    if (input != null && (!input._belongs(route) || route._taps?._slot(input)?.active == false)) return;
    if (route._owner == null || route._owner == input) host.focusOnDown(down, entry);
  }
}

/// 指针是否仍按住、是否在等滚动判定、是否已经显示，分别记录。
final class _PressState {
  _PressState() : assert(++BenchmarkProbe.eventPressStateInstantiateCount > 0);

  int? pointer;
  bool shown = false;
  bool pending = false;
  EventInputHost? visual;
  Timer? hold;
}

extension _PressFeedback on EventEngin {
  /// 只推迟视觉反馈，原始输入、TapDown 和长按不等。重新按下会收回上次保留的颜色。
  void _press(_Route route) {
    // 只有仍在显示的在途按压占用反馈；待确认和 TapUp 重入都不能阻挡新指针。
    if (pressed && !_pressState!.pending) return;
    final state = _pressState ??= _PressState();
    state.hold?.cancel();
    state.pointer = route.pointer;
    route._feedback |= route._prepress != null || onTapChanged != null || _event?.onTapUp != null;
    final touch = route.down.kind == .touch && route._directPress != _render;
    state.visual = touch && _render is EventInputHost ? _render as EventInputHost : null;
    state.pending = touch && (route._prepress?.covers(_render) ?? false);
    if (!touch || state.pending) return _show(!state.pending);
    _enter(state, kPressTimeout);
  }

  /// 离散样式短暂保留；有进入动画时由时间线收尾。松手再取当前撤销入口，不跨重建缓存。
  void _enter(_PressState state, Duration duration) {
    final pointer = state.pointer;
    _show(true);
    if (_pressState != state || state.pointer != pointer || state.visual?.cancelFeedback != null) return;
    state.hold = Timer(duration, () {
      if (state.pointer == null) _show(false);
    });
  }

  /// TapUp 仍可取消。只有轻点成立才补画，取消不能遗留保留期或启动进入动画。
  void _release({bool tapped = false}) {
    final state = _pressState;
    if (state == null || state.pointer == null) return;
    state.pointer = null;
    if (!tapped) return _show(false);
    if (state.pending) {
      state.pending = false;
      _enter(state, const .new(milliseconds: 64));
      if (_pressState != state || state.pointer != null) return;
    }
    if (state.shown && state.hold?.isActive == true) {
      EventEngin._retaining.add(this);
    } else {
      if (state.shown && _keyboard?.held?.isNotEmpty != true) _cancelFeedback = state.visual?.cancelFeedback;
      _show(false);
    }
  }

  VoidCallback? _endFeedback() {
    final callback = _cancelFeedback;
    _cancelFeedback = null;
    if (callback != null) _settle();
    return callback;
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
