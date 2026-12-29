part of '../engin.dart';

/// 一条触摸路线共用一个预按压截止时间，只让实际参与滚动的视口以内的节点等待。
/// DragDown 结束后才读取边界，此时已被截断的视口不会影响按压。
final class _Prepress(this.route) {
  final _Route route;
  late EventEngin boundary;
  late final int end = route.hosts.indexOf(boundary);
  Timer? timer;
  int _waiting = 0;

  void add() {
    if (++_waiting == 1) timer = Timer(kPressTimeout, _reveal);
  }

  void remove() {
    if (--_waiting == 0) timer?.cancel();
  }

  /// 前一个节点的反馈可能同步取消、禁用其他节点，甚至用同号指针开启新路线。
  void _reveal() {
    for (final host in route.hosts) {
      if (route._closed || route._ended) return;
      final state = host._pressState;
      if (state == null || state.pending != this) continue;
      state.stopWaiting();
      final slot = route._taps?._slot(host);
      if (!host._live || slot?.active == false) {
        host._release();
      } else if (slot?.outside != true) {
        host._show(true);
      }
    }
  }
}

/// 指针是否仍按住、是否在等滚动判定、是否已经显示，分别记录。
final class _PressState {
  _PressState() : assert(++BenchmarkProbe.eventPressStateInstantiateCount > 0);

  int? pointer;
  bool shown = false;
  _Prepress? pending;
  Timer? hold;

  void stopWaiting() {
    pending?.remove();
    pending = null;
  }
}

extension _PressFeedback on EventEngin {
  /// 压下立即生效；只推迟视觉反馈，不推迟原始输入、TapDown 或长按识别。
  void _press(_Route route, int index) {
    if (_pressed != null) return;
    final state = _pressState ??= _PressState();
    state.hold?.cancel();
    state.hold = null;
    state.pointer = route.pointer;
    if (route.down.kind == .touch && route._directPress != _render) {
      final pending = route._prepress;
      if (pending != null && index < pending.end) {
        state.pending = pending..add();
        // 上一次轻点可能还在显示，不能让它延续到本次起滑。
        _show(false);
        return;
      }
      // 非滚动区保留即时按下、从按下算起最短 100ms 的触摸反馈。
      state.hold = Timer(kPressTimeout, () {
        if (state.pointer == null) _show(false);
      });
    }
    _show(true);
  }

  /// 只有未显示就已确认的轻点才从抬手起补亮 64ms，取消和已显示的预按压都立即收尾。
  void _release({bool tapped = false}) {
    final state = _pressState;
    if (state == null || state.pointer == null) return;
    state.pointer = null;
    if (tapped && state.pending != null) {
      state.stopWaiting();
      state.hold = Timer(const .new(milliseconds: 64), () => _show(false));
      EventEngin._retaining.add(this);
      _show(true);
    } else if (tapped && state.shown && state.hold?.isActive == true) {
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
      state.stopWaiting();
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
    if (!_feedback) return;
    for (final host in hosts) {
      if (_closed) return;
      if (host._pressed != pointer) continue;
      final eligible = _taps?._slot(host)?.active ?? !host._shape.gesture;
      host._release(tapped: tapped && eligible && host._live);
    }
  }
}
