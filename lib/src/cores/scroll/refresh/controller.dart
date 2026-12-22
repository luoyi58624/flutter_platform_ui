part of 'index.dart';

/// 程序化控制一个已挂载的刷新器。
class ElRefreshController {
  /// 创建可绑定到一个刷新器的控制器。
  ElRefreshController();

  _RefreshMotion? _motion;

  /// 触发刷新并等待本次任务结束，不等待完成提示和收起动画。
  ///
  /// 刷新中重复调用返回同一 Future，回调异常原样传递给调用方。
  /// 未挂载或当前无法触发时立即完成。[close] 不会取消已发出的请求。
  Future<void> show() => _motion?.show() ?? Future<void>.value();

  /// 提前收起指示器，已开始的请求继续由调用方管理。
  void close() => _motion?.close();

  void _attach(_RefreshMotion motion) {
    assert(_motion == null || identical(_motion, motion), '一个 ElRefreshController 只能绑定一个刷新器');
    _motion = motion;
  }

  void _detach(_RefreshMotion motion) {
    if (identical(_motion, motion)) _motion = null;
  }
}

/// 内容让位式回位弹簧：WebKit 橡皮筋回弹的临界阻尼（刚度 20/s，约 250ms 收束），
/// 比 Flutter 官方 bouncing 弹簧快一倍多，对应 iOS 真机利落的回位手感。

final _settleSpring = SpringDescription.withDampingRatio(mass: 0.5, stiffness: 200, ratio: 1);

/// 悬浮式停靠与收回的补间，取自 androidx SwipeRefreshLayout。
const _dockDuration = Duration(milliseconds: 200);
const _dockCurve = Curves.easeOutQuart;

/// 悬浮式完成后收起的补间：缓起缓收，缩小过程才看得见。
const _finishDuration = Duration(milliseconds: 150);
const _finishCurve = Curves.easeInOutSine;

/// 刷新状态：作为滚动协作方接收越界位移，维护拉出距离与刷新状态。
///
/// 位移使用协作链的手指方向：正值朝滚动起点外侧拉出，负值收回。
final class _RefreshMotion extends ElNestedScrollParent {
  _RefreshMotion(this.position, this.refresher, this.onRefresh)
    : _settle = AnimationController.unbounded(vsync: position.context.vsync) {
    _settle.addListener(() {
      _pulled = math.max(0.0, _settle.value);
      _publish();
    });
  }

  ElScrollHostPosition position;
  ElRefresher refresher;
  Future<void> Function() onRefresh;

  final AnimationController _settle;
  Timer? _finishHold;
  Completer<void>? _request;
  ElRefreshIndicatorStatus? _status;
  double _pulled = 0;

  // 刷新器变化在下一次状态变化时进入快照。
  late final _snapshot = ValueNotifier(_compose());

  /// 本 Sliver 需要占出的真实滚动范围。
  double get gap => refresher.movesContent ? _pulled : 0;

  /// 是否需要绘制指示器。
  bool get active => _status != null;

  bool get _pulling => _status == .drag || _status == .armed;

  // ───────────────────────── 滚动协作 ─────────────────────────

  @override
  double onNestedPostScroll(double unconsumed, ElScrollDeltaSource source) {
    // 只有手指拖动能拉出刷新，惯性撞到边界不算；刷新进行中多余的位移交还正文物理。
    final idle = _status == null || _status == .canceled;
    if (unconsumed <= 0 || source != .touchDrag || refresher.triggerExtent <= 0 || !(idle || _pulling)) return 0;
    _dragTo(_pulledAfter(unconsumed));
    return unconsumed;
  }

  @override
  double onNestedPreScroll(double delta, ElScrollDeltaSource source) {
    // 反向移动先收回拉距，收完之前正文不动。
    if (delta >= 0 || !_pulling) return 0;
    final consumed = math.max(delta, -_pulled);
    _dragTo(_pulled + consumed);
    return consumed;
  }

  @override
  double onNestedPreFling(double velocity) {
    if (!_pulling) return velocity;
    if (_status == .armed) {
      unawaited(_startRefresh(byGesture: true));
    } else {
      _cancelPull();
    }
    // 只拦截继续下拉的速度。上甩交还滚动链，让位式的间隙已计入滚动范围。
    return velocity < 0 ? velocity : 0;
  }

  @override
  void onNestedScrollCancel() => _cancelPull();

  // 拖动被其他滚动命令接管时没有松手信号，按取消处理；正常松手到这里时状态已经离开拉出。
  @override
  void onNestedScrollEnd() => _cancelPull();

  double _pulledAfter(double delta) {
    if (!refresher.movesContent) return _pulled + delta;
    // 让位式沿用官方 Bouncing 的越界阻尼：拉得越深越重，并受刷新器的上限约束。
    final depth = (_pulled / position.viewportDimension).clamp(0.0, 1.0);
    final next = _pulled + delta * 0.52 * (1 - depth) * (1 - depth);
    return math.min(next, refresher.maxPullExtent ?? double.infinity);
  }

  // ───────────────────────── 状态 ─────────────────────────

  /// 手指直接决定拉距：状态随距离在未激活、drag、armed 之间切换。
  void _dragTo(double pulled) {
    _settle.stop();
    _pulled = math.max(0.0, pulled);
    _status = _pulled <= precisionErrorTolerance
        ? null
        : _pulled >= refresher.triggerExtent
        ? .armed
        : .drag;
    _publish();
  }

  void _cancelPull() {
    if (!_pulling) return;
    _status = .canceled;
    _settleTo(0);
  }

  Future<void> _startRefresh({required bool byGesture}) {
    if (byGesture && refresher.hapticOnTrigger) HapticFeedback.mediumImpact();
    _status = .refresh;
    // 先登记任务，再触发动画和回调，保证同步重入也能拿到同一 Future。
    final request = _request = Completer<void>();
    final waitForDocking = !refresher.movesContent;
    final docking = _settleTo(refresher.refreshingExtent);
    final result = Future<void>.sync(onRefresh).whenComplete(() async {
      if (!identical(_request, request)) return;
      // 悬浮指示器进入完成态会直接画在停靠位，因此快速刷新也要先播完停靠动画。
      if (waitForDocking) {
        try {
          await docking.orCancel;
        } on TickerCanceled {
          return;
        }
      }
      if (!identical(_request, request)) return;
      _request = null;
      _status = .done;
      _publish();
      // 完成视觉先停留 finishDelay，再收起。
      _finishHold = Timer(refresher.finishDelay, () => _settleTo(0, finishing: true));
    });
    request.complete(result);
    return request.future;
  }

  /// 把拉距送到 [target]；回到 0 后回到未激活。
  TickerFuture _settleTo(double target, {bool finishing = false}) {
    _settle.value = _pulled;
    final run = refresher.movesContent
        ? _settle.animateWith(SpringSimulation(_settleSpring, _pulled, target, 0))
        : _settle.animateTo(
            target,
            duration: finishing ? _finishDuration : _dockDuration,
            curve: finishing ? _finishCurve : _dockCurve,
          );
    // 被新的拖动打断时这个 Future 不会完成，状态交给打断它的一方。
    run.then((_) {
      _pulled = target;
      if (target == 0) _status = null;
      _publish();
    });
    return run;
  }

  ElRefreshSnapshot _compose() =>
      ElRefreshSnapshot(status: _status, pulledExtent: _pulled, triggerExtent: refresher.triggerExtent);

  void _publish() => _snapshot.value = _compose();

  void dispose() {
    // 置空状态让仍在进行的 onRefresh 完成后不再回写。
    _status = null;
    _request = null;
    _finishHold?.cancel();
    _settle.dispose();
    _snapshot.dispose();
  }

  ValueListenable<ElRefreshSnapshot> get snapshot => _snapshot;

  Future<void> show() {
    final request = _request;
    if (request != null) return request.future;
    if (_status == null && refresher.triggerExtent > 0) return _startRefresh(byGesture: false);
    return Future<void>.value();
  }

  void close() {
    if (_status == null || _status == .canceled) return;
    _request = null;
    _finishHold?.cancel();
    _status = .canceled;
    _settleTo(0, finishing: true);
  }
}
