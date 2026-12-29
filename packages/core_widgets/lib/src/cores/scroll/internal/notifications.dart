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

/// 每条轴自己记录尚未送达的起点与用户方向，不另挂位移、尺寸和活动的中转监听。
final class _Axis extends ScrollHostPosition {
  _Axis(ScrollState state, AxisDirection direction, [double initial = 0]) : super.internal(state, initial, direction) {
    // 使用 ChangeNotifier 的异常隔离，祖先通知抛错也不能阻断正文更新或结束运动。
    addListener(() {
      if (layoutStart == null) state._publish();
    });
    isScrollingNotifier.addListener(state._activityChanged);
  }

  (AxisDirection, _Dimensions?, double)? _reported;
  double? _from;
  bool _dispatching = false;
  // null 表示当前不存在尚未配对 End 的 Start。
  ScrollDirection? _direction;

  @override
  void corrected() => state._schedule();

  @override
  void moved(double before) {
    _from ??= before;
    notifyListeners();
  }

  void reset() {
    _from = null;
    _reported = null;
    _direction = null;
  }

  /// 换向会原地重绑主位置，必须在 bind 前截取原轴终点，不能用新方向补发旧 End。
  void finishBeforeRebind() {
    final source = state._viewKey.currentContext;
    if (_direction != null && source != null) {
      final snapshot = metrics;
      final idle = _direction != .idle;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!state.mounted || !state._active || state._viewKey.currentContext != source || !source.mounted) return;
        ScrollEndNotification(metrics: snapshot, context: source).dispatch(source);
        if (idle) UserScrollNotification(metrics: snapshot, context: source, direction: .idle).dispatch(source);
      });
    }
    reset();
  }

  BuildContext? get _source {
    if (!alive || !state._active || !hasDimensions || state._positionOf(axis) != this) return null;
    final context = state._viewKey.currentContext;
    return context != null && context.mounted && context.findRenderObject()?.attached == true ? context : null;
  }

  /// 初次测量、换向、重新移接或有效范围变化才发尺寸。收缩夹断只改变快照。
  void dimensions() {
    final next = (axisDirection, range, devicePixelRatio);
    if (_reported == next) return;
    final source = _source;
    if (source == null) return;
    _reported = next;
    ScrollMetricsNotification(metrics: metrics, context: source).dispatch(source);
  }

  void _start(BuildContext source) {
    if (_direction != null) return;
    _direction = .idle;
    ScrollStartNotification(
      metrics: metrics.copyWith(pixels: _from),
      context: source,
    ).dispatch(source);
  }

  void _user(BuildContext source, ScrollDirection direction) {
    if (_direction == direction) return;
    _direction = direction;
    UserScrollNotification(metrics: metrics, context: source, direction: direction).dispatch(source);
  }

  /// 祖先可能在 Start、Update 或 End 中同步定位。先清掉本笔，再检查是否有新位移，
  /// 避免在新命令之后继续发送旧终点或递归派发同一笔。
  void flush({bool endOnly = false}) {
    if (_dispatching) return;
    if (!endOnly && layoutStart != null) {
      final before = layoutStart!;
      if (hasDimensions && (pixels - before).abs() > precisionErrorTolerance) {
        _from ??= before;
        notifyListeners();
      }
      layoutStart = null;
    }
    if (_from == null && _direction == null) return;
    if (endOnly && (_from != null || isScrollingNotifier.value)) return;
    final source = _source;
    if (source == null) return;
    _dispatching = true;
    try {
      while (_source == source) {
        if (_from == null) {
          if (_direction == null || isScrollingNotifier.value) break;
          final idle = _direction != .idle;
          _direction = null;
          ScrollEndNotification(metrics: metrics, context: source).dispatch(source);
          if (idle && _source == source) {
            UserScrollNotification(metrics: metrics, context: source, direction: .idle).dispatch(source);
          }
          continue;
        }
        final delta = pixels - _from!;
        final direction = delta > 0 ? ScrollDirection.reverse : ScrollDirection.forward;
        if (delta == 0) {
          _from = null;
        } else if (_direction == null) {
          _start(source);
        } else if (userInput && _direction != direction) {
          _user(source, direction);
        } else {
          _from = null;
          ScrollUpdateNotification(metrics: metrics, context: source, scrollDelta: delta).dispatch(source);
        }
      }
    } finally {
      _dispatching = false;
    }
  }

  /// 只有经过嵌套、刷新、弹性与边缘效果协商后仍被拒绝的输入才到这里。
  @override
  void overscroll(double excess) {
    final source = _source;
    if (source == null || excess == 0) return;
    _start(source);
    if (isDirectDrag && _source == source) {
      _user(source, excess > 0 ? .reverse : .forward);
      if (isDirectDrag) {
        OverscrollNotification(metrics: metrics, context: source, overscroll: excess).dispatch(source);
      }
    }
  }
}
