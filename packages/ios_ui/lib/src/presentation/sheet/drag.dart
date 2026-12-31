part of 'index.dart';

/// 抓手、面板空白处和正文列表共享手势进度。只消费真实的触摸拖动；列表惯性、
/// 鼠标滚轮和横向手势不能意外关闭页面。
class _SheetDrag extends NestedScrollParent {
  _SheetDrag(this.route);

  final CupertinoSheetRoute<dynamic> route;
  double height = 0;
  double _direction = 1;
  bool _active = false;
  bool _closing = false;

  @override
  Axis get nestedScrollAxis => .vertical;

  Widget wrap(Widget child) {
    if (!route.enableDrag) return child;
    return Div(
      event: .new(
        behavior: .opaque,
        config: .touchDrag,
        onVerticalDragUpdate: (event) {
          final delta = event.remainingPrimaryDelta(.vertical);
          if (_move(delta) != 0) event.eagerGesture(cancelSelfTap: true);
        },
        onVerticalDragEnd: (event) => _settle(event.primaryVelocity ?? 0),
        onVerticalDragCancel: (_) => _cancel(),
      ),
      child: NestedScroll(parent: this, child: child),
    );
  }

  /// 用面板实际高度换算位移；达到全高后余量交还列表。不要直接改路由控制器，
  /// 否则拖到屏幕外再取消会让 Navigator 提前销毁页面。
  double _move(double delta) {
    if (_closing || !route.isCurrent || route.animation?.isCompleted != true || height <= 0) return 0;
    final before = route._extent.value;
    final lower = route.barrierDismissible ? 0.0 : (route.detents.contains(CupertinoSheetDetent.medium) ? .5 : 1.0);
    final after = (before - delta / height).clamp(lower, route.detents.contains(CupertinoSheetDetent.large) ? 1.0 : .5);
    if (before == after) return 0;
    _active = true;
    route._extent.value = after;
    return (before - after) * height;
  }

  /// 松手速度只影响落点，回弹从当前进度开始。PopScope 拒绝离开时恢复原档。
  void _settle(double velocity) {
    if (!_active || !route.isCurrent) return;
    _active = false;
    final predicted = route._extent.value - velocity.clamp(-2200, 2200) * .16 / math.max(height, 1.0);
    final medium = route.detents.contains(CupertinoSheetDetent.medium);
    if (route.barrierDismissible && predicted < (medium ? .25 : .5)) {
      _dismiss();
      return;
    }
    route.snapTo(medium && (predicted < .75 || !route.detents.contains(CupertinoSheetDetent.large)) ? .medium : .large);
  }

  Future<void> _dismiss() async {
    _closing = true;
    try {
      await route.navigator!.maybePop();
    } finally {
      _closing = false;
      if (route.isCurrent) route.snapTo(route.currentDetent);
    }
  }

  void _cancel() {
    if (!_active) return;
    _active = false;
    if (route.isCurrent) route.snapTo(route.currentDetent);
  }

  @override
  void onNestedScrollStartFrom(ScrollState state, Axis axis, ScrollDeltaSource source) {
    _direction = axisDirectionIsReversed(state.axisDirectionOf(axis)!) ? -1 : 1;
  }

  /// 上推先展开；下拉先让内容滚回顶部，只有正文走不完的部分才能拉动面板。
  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    if (source != .touchDrag || !_active && delta * _direction > 0) return 0;
    final used = _direction * _move(delta * _direction);
    if (_active && route._extent.value == 1 && (delta - used).abs() > .01) {
      // 正文已接管剩余位移和甩动，松手时不会再经过面板的 _settle。
      _active = false;
      route.snapTo(.large);
    }
    return used;
  }

  @override
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) {
    if (source != .touchDrag || unconsumed * _direction < 0) return 0;
    return _direction * _move(unconsumed * _direction);
  }

  @override
  double onNestedPreFling(double velocity) {
    if (!_active) return velocity;
    _settle(_direction * velocity);
    return 0;
  }

  @override
  void onNestedScrollCancel() => _cancel();

  @override
  void onNestedScrollEnd() => _cancel();
}
