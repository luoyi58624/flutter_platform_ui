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

/// 每条轴独立保留一次活动的边界。事件只通过 Flutter 的 Notification 冒泡，
/// 不持有任何消费端，也不以两轴合并的 isScrolling 推断单轴是否停稳。
class _AxisEvents {
  _AxisEvents(this.position);
  final ScrollHostPosition position;
  (AxisDirection, double, double, double, double)? _range;
  double? _from;
  bool _open = false, _dispatching = false;
  ScrollDirection _direction = .idle;

  /// 同一批写入只保留最早的真实起点，静默校正不经过这里。
  void moved() => _from ??= position.previousPixels;

  /// 活动开关可能发生在重入命令写入之前，不能借此提前发布上一笔的候选坐标。
  void finishIfIdle() {
    if (_open && _from == null && !position.isScrollingNotifier.value) flush();
  }

  void reset() {
    _from = null;
    _range = null;
    _direction = .idle;
    _open = false;
  }

  /// 换向会原地重绑主位置，必须在 bind 前截取原轴终点，不能用新方向补发旧 End。
  void finishBeforeRebind() {
    final state = position.state;
    final source = state._viewKey.currentContext;
    if (_open && source != null) {
      final metrics = position.metrics;
      final idle = _direction != .idle;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!state.mounted || !state._active || state._viewKey.currentContext != source || !source.mounted) return;
        ScrollEndNotification(metrics: metrics, context: source).dispatch(source);
        if (idle) UserScrollNotification(metrics: metrics, context: source, direction: .idle).dispatch(source);
      });
    }
    reset();
  }

  BuildContext? get _source {
    final state = position.state;
    if (!position.alive || !state._active || !position.hasDimensions || state._positionOf(position.axis) != position) {
      return null;
    }
    final context = state._viewKey.currentContext;
    return context != null && context.mounted && context.findRenderObject()?.attached == true ? context : null;
  }

  /// 初次测量、换向、重新移接或有效范围变化才发尺寸。收缩夹断只改变快照。
  void dimensions() {
    if (!position.hasDimensions) {
      _range = null;
      return;
    }
    final next = (
      position.axisDirection,
      position.viewportDimension,
      position.minScrollExtent,
      position.maxScrollExtent,
      position.devicePixelRatio,
    );
    if (_range == next) return;
    final source = _source;
    if (source == null) return;
    _range = next;
    ScrollMetricsNotification(metrics: position.metrics, context: source).dispatch(source);
  }

  void _start(BuildContext source) {
    if (_open) return;
    _open = true;
    final metrics = position.metrics;
    ScrollStartNotification(
      metrics: _from == null ? metrics : metrics.copyWith(pixels: _from),
      context: source,
    ).dispatch(source);
  }

  void _user(BuildContext source, ScrollDirection direction) {
    if (direction == _direction) return;
    _direction = direction;
    UserScrollNotification(metrics: position.metrics, context: source, direction: direction).dispatch(source);
  }

  /// 祖先可能在 Start、Update 或 End 中同步定位。先清掉本笔，再检查是否有新位移，
  /// 避免在新命令之后继续发送旧终点或递归派发同一笔。
  void flush() {
    if (_dispatching || (_from == null && !_open)) return;
    final source = _source;
    if (source == null) return;
    _dispatching = true;
    try {
      while (_source == source) {
        final before = _from;
        if (before != null) {
          if (before == position.pixels) {
            _from = null;
            continue;
          }
          if (!_open) {
            _start(source);
            continue;
          }
          final delta = position.pixels - before;
          if (position.userInput) {
            final direction = delta > 0 ? ScrollDirection.reverse : ScrollDirection.forward;
            if (_direction != direction) {
              _user(source, direction);
              continue;
            }
          }
          _from = null;
          ScrollUpdateNotification(metrics: position.metrics, context: source, scrollDelta: delta).dispatch(source);
          continue;
        }
        if (!_open || position.isScrollingNotifier.value) break;
        _open = false;
        ScrollEndNotification(metrics: position.metrics, context: source).dispatch(source);
        if (_source == source) _user(source, .idle);
      }
    } finally {
      _dispatching = false;
    }
  }

  /// 只有经过嵌套、刷新、弹性与边缘效果协商后仍被拒绝的输入才到这里。
  void overscroll(double excess) {
    final source = _source;
    if (source == null || excess == 0) return;
    _start(source);
    if (position.isDirectDrag && _source == source) {
      _user(source, excess > 0 ? .reverse : .forward);
      if (position.isDirectDrag) {
        OverscrollNotification(metrics: position.metrics, context: source, overscroll: excess).dispatch(source);
      }
    }
  }
}
