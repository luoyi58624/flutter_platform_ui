part of '../scroll.dart';

/// 先写全所有通道的快照，再通知。监听器重入时只发布尚未报告的最新值。
class _Reading<T> extends ChangeNotifier implements ValueListenable<T> {
  _Reading(this.value) : _reported = value;
  @override
  T value;
  T _reported;

  void publish({bool rebind = false}) {
    if (!rebind && _reported == value) return;
    _reported = value;
    notifyListeners();
  }
}

/// 只从 State 的最终值生成不可变的 SDK 通知，不另挂中转监听。
extension _Notifications on ScrollState {
  void _moved(_ScrollData p, double before) {
    p.from ??= before;
    try {
      _publish();
    } catch (error, trace) {
      // 祖先通知抛错也不能阻断正文更新或结束运动。
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: trace));
    }
    if (!_disposed) p.changes.value++;
  }

  void _resetEvents(_ScrollData? p) {
    p?.from = null;
    p?.reported = null;
    p?.user = null;
  }

  /// 换轴或换视口前截取旧行程与终点。装饰器独立撤下正文时，由仍挂载的宿主结束会话。
  void _finishBeforeRebind(_ScrollData p) {
    if (p.user != null) {
      final source = _viewKey.currentContext;
      final snapshot = _metrics(p);
      final idle = p.user != .idle;
      void end(BuildContext origin) {
        ScrollEndNotification(metrics: snapshot, context: origin).dispatch(origin);
        if (idle) UserScrollNotification(metrics: snapshot, context: origin, direction: .idle).dispatch(origin);
      }

      void finish() {
        if (!mounted || !_active) return;
        // Scroll 的直接子节点始终是本层输入宿主，Scroll.of 和通知深度都不依赖已移除的正文。
        if (source != null && source.mounted) return end(source);
        context.visitChildElements(end);
      }

      final binding = SchedulerBinding.instance;
      if (binding.schedulerPhase == .postFrameCallbacks) {
        scheduleMicrotask(finish); // 先让 State 完成复位，不依赖下一帧。
      } else {
        binding.addPostFrameCallback((_) => finish());
      }
    }
    _resetEvents(p);
  }

  BuildContext? _source(_ScrollData p) {
    if (!mounted || !_active || p.range == null || _enabled(p.axis) != p) return null;
    final context = _viewKey.currentContext;
    return context != null && context.mounted && context.findRenderObject()?.attached == true ? context : null;
  }

  /// 初次测量、换向、重新移接或有效范围变化才发尺寸。收缩夹断只改变快照。
  void _sendMetrics(_ScrollData p) {
    final next = (p.direction, p.range, _ratio);
    if (p.reported == next) return;
    final source = _source(p);
    if (source == null) return;
    p.reported = next;
    ScrollMetricsNotification(metrics: _metrics(p), context: source).dispatch(source);
  }

  void _start(_ScrollData p, BuildContext source) {
    if (p.user != null) return;
    p.user = .idle;
    ScrollStartNotification(
      metrics: _metrics(p).copyWith(pixels: p.from),
      context: source,
    ).dispatch(source);
  }

  void _user(_ScrollData p, BuildContext source, ScrollDirection direction) {
    if (p.user == direction) return;
    p.user = direction;
    UserScrollNotification(metrics: _metrics(p), context: source, direction: direction).dispatch(source);
  }

  /// 祖先可能在 Start、Update 或 End 中同步定位。先清掉本笔，再检查是否有新位移，
  /// 避免在新命令之后继续发送旧终点或递归派发同一笔。
  void _flush(_ScrollData p, bool endOnly) {
    if (p.dispatching) return;
    if (!endOnly && p.layoutStart != null) {
      final before = p.layoutStart!;
      p.layoutStart = null;
      if (p.range != null && (p.pixels - before).abs() > precisionErrorTolerance) {
        p.from ??= before;
        p.changes.value++;
      }
    }
    if (p.from == null && p.user == null) return;
    if (endOnly && (p.from != null || p.active.value)) return;
    final source = _source(p);
    if (source == null) return;
    p.dispatching = true;
    try {
      while (_source(p) == source) {
        if (p.from == null) {
          if (p.user == null || p.active.value) break;
          final idle = p.user != .idle;
          p.user = null;
          ScrollEndNotification(metrics: _metrics(p), context: source).dispatch(source);
          if (idle && _source(p) == source) {
            UserScrollNotification(metrics: _metrics(p), context: source, direction: .idle).dispatch(source);
          }
          continue;
        }
        final delta = p.pixels - p.from!;
        final direction = delta > 0 ? ScrollDirection.reverse : ScrollDirection.forward;
        if (delta == 0) {
          p.from = null;
        } else if (p.user == null) {
          _start(p, source);
        } else if ((p.motion == .drag || p.motion == .wheel || p.motion == .thumb) && p.user != direction) {
          _user(p, source, direction);
        } else {
          p.from = null;
          ScrollUpdateNotification(metrics: _metrics(p), context: source, scrollDelta: delta).dispatch(source);
        }
      }
    } finally {
      p.dispatching = false;
    }
  }

  /// 只有经过嵌套、刷新、弹性与边缘效果协商后仍被拒绝的输入才到这里。
  void _overscroll(_ScrollData p, double excess) {
    final source = _source(p);
    if (source == null || excess == 0) return;
    _start(p, source);
    if (p.motion == .drag && _source(p) == source) {
      _user(p, source, excess > 0 ? .reverse : .forward);
      if (p.motion == .drag) {
        OverscrollNotification(metrics: _metrics(p), context: source, overscroll: excess).dispatch(source);
      }
    }
  }
}
