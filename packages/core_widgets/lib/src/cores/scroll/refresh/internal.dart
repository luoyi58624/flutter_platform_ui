part of '../scroll.dart';

/// 刷新状态：作为滚动协作方接收越界位移，维护拉出距离与刷新状态。
///
/// 位移使用协作链的手指方向：正值朝滚动起点外侧拉出，负值收回。
final class _RefreshMotion extends NestedScrollParent {
  _RefreshMotion(this.position, this.refresher, this._onRefresh)
    : _settle = AnimationController.unbounded(vsync: position.vsync) {
    _settle.addListener(() {
      if (_settling == null) return;
      _pulled = math.max(0.0, _settle.value);
      _publish();
    });
  }

  /// 内容让位式指示器使用临界阻尼弹簧停靠和回位。
  static final _settleSpring = SpringDescription.withDampingRatio(mass: 0.5, stiffness: 200, ratio: 1);

  /// 悬浮式停靠与取消时的回位补间，取自 AndroidX SwipeRefreshLayout。
  static const _dockDuration = Duration(milliseconds: 200);
  static const _dockCurve = Curves.easeOutQuart;

  /// 悬浮式完成或主动关闭时缓起缓收。
  static const _finishDuration = Duration(milliseconds: 150);
  static const _finishCurve = Curves.easeInOutSine;

  final ScrollHostPosition position;
  Refresher refresher;
  Future<void> Function()? _onRefresh;
  _RenderBoxRefresh? _indicator;

  final AnimationController _settle;
  TickerFuture? _settling;
  Timer? _finishHold;
  Completer<void>? _request;
  RefreshIndicatorStatus? _status;
  double _pulled = 0;

  late final _snapshot = ValueNotifier(_compose());

  /// 切换预设不更换快照、请求或动画。构建阶段不能通知尚未卸载的旧指示器。
  void update(Refresher config, Future<void> Function() callback) {
    _onRefresh = callback;
    if (identical(refresher, config)) return;
    final changed = refresher.triggerExtent != config.triggerExtent;
    refresher = config;
    if (!changed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_onRefresh == null) return;
      if (_pulling) {
        if (!_ready) {
          _cancelPull();
          return;
        }
        _status = _pulled >= refresher.triggerExtent ? .armed : .drag;
      }
      _publish();
    });
  }

  /// 仅有配置而尚未装入真实视口（或被外部装饰器撤下）时，不能发起请求。
  bool get _ready =>
      _indicator != null &&
      position.hasDimensions &&
      position.viewportDimension > 0 &&
      refresher.triggerExtent.isFinite &&
      refresher.triggerExtent > 0;

  /// 刷新指示器需要占出的真实滚动范围。
  double get gap => refresher.movesContent ? _pulled : 0;

  /// 是否需要绘制指示器。
  bool get active => _status != null;

  bool get _pulling => _status == .drag || _status == .armed;

  // ───────────────────────── 滚动协作 ─────────────────────────

  @override
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) {
    // 只有手指拖动能拉出刷新，惯性撞到边界不算；刷新进行中多余的位移交还正文物理。
    final idle = _status == null || _status == .canceled;
    if (unconsumed <= 0 || source != .touchDrag || !_ready || !(idle || _pulling)) {
      return 0;
    }
    _dragTo(_pulledAfter(unconsumed));
    return unconsumed;
  }

  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    // 反向移动先收回拉距，收完之前正文不动。
    if (delta >= 0 || !_pulling) return 0;
    final consumed = math.max(delta, -_pulled);
    _dragTo(_pulled + consumed);
    return consumed;
  }

  @override
  double onNestedPreFling(double velocity) {
    if (!_pulling) return velocity;
    if (_status == .armed && _ready) {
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
    return math.min(next, refresher.maxPullExtent ?? .infinity);
  }

  // ───────────────────────── 状态 ─────────────────────────

  /// 手指直接决定拉距：状态随距离在未激活、drag、armed 之间切换。
  void _dragTo(double pulled) {
    _settling = null;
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
    // 先登记任务，再触发动画和回调，保证同步重入也能拿到同一 Future。
    final callback = _onRefresh!;
    final request = _request = Completer<void>();
    _status = .refresh;
    if (byGesture && refresher.hapticOnTrigger) HapticFeedback.mediumImpact();
    final waitForDocking = !refresher.movesContent;
    final docking = _settleTo(refresher.refreshingExtent);
    final result = Future<void>.sync(callback).whenComplete(() async {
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
      // 完成视觉先停留 finishDelay，再收起。
      _finishHold = Timer(refresher.finishDelay, () => _settleTo(0, finishing: true));
      _publish();
    });
    request.complete(result);
    return request.future;
  }

  /// 把拉距送到 [target]；回到 0 后回到未激活。
  TickerFuture _settleTo(double target, {bool finishing = false}) {
    // 重设起点会同步触发监听；等新动画登记完再发布，以便监听中 close 也能正确接管。
    _settling = null;
    _settle.value = _pulled;
    final run = refresher.movesContent
        ? _settle.animateWith(SpringSimulation(_settleSpring, _pulled, target, 0))
        : _settle.animateTo(
            target,
            duration: finishing ? _finishDuration : _dockDuration,
            curve: finishing ? _finishCurve : _dockCurve,
          );
    // 动画可能已完成、但此回调尚未运行。不能用旧终点覆盖后来的拖动或收起。
    _settling = run;
    run.then((_) {
      if (_settling != run) return;
      _settling = null;
      _pulled = target;
      if (target == 0 && _status != .refresh) _status = null;
      _publish();
    });
    _publish();
    return run;
  }

  RefreshSnapshot _compose() => .new(status: _status, pulledExtent: _pulled, triggerExtent: refresher.triggerExtent);

  void _publish() => _snapshot.value = _compose();

  /// 仅由 ScrollState 在禁用或卸载时释放。旧 Future 仍向原调用方报告结果。
  void dispose() {
    _onRefresh = null;
    _status = null;
    _request = null;
    _settling = null;
    _indicator?._unsubscribe();
    _finishHold?.cancel();
    _settle.dispose();
    _snapshot.dispose();
  }

  ValueListenable<RefreshSnapshot> get snapshot => _snapshot;

  Future<void> show() {
    final request = _request;
    if (request != null) return request.future;
    if (_status == null && _ready) {
      return _startRefresh(byGesture: false);
    }
    return .value();
  }

  void close() {
    if (_status == null || _status == .canceled) return;
    _request = null;
    _finishHold?.cancel();
    _status = .canceled;
    _settleTo(0, finishing: true);
  }
}

/// 三种视口共用的刷新指示器，只在启用下拉刷新时挂载。
final class _ScrollRefresh extends SingleChildRenderObjectWidget {
  _ScrollRefresh({required this.motion})
    : super(child: Builder(builder: (context) => motion.refresher.buildIndicator(context, motion.snapshot)));

  final _RefreshMotion motion;

  @override
  _RenderBoxRefresh createRenderObject(BuildContext context) => .new(motion);

  @override
  void updateRenderObject(BuildContext context, _RenderBoxRefresh renderObject) {
    renderObject.update(motion);
  }
}

/// 负责刷新状态和指示器绘制，间隙由父视口计入滚动范围。
final class _RenderBoxRefresh extends RenderProxyBox implements RenderBoxRefresh {
  _RenderBoxRefresh(this._motion);

  _RefreshMotion _motion;
  final _clip = LayerHandle<ClipRectLayer>();

  @override
  bool get movesContent => _motion.refresher.movesContent;

  @override
  double get gap => _motion.gap;

  @override
  bool get active => _motion.active;

  /// 更换状态先退订旧协作链；仅切换指示器外观时也需重新核对正文间隙。
  void update(_RefreshMotion motion) {
    if (_motion != motion) {
      _unsubscribe();
      _motion = motion;
      if (attached) _subscribe();
    }
    _handleMotion();
  }

  // 指示器铺满视口，约束是紧的。间隙变化需要直接通知使用它的父布局。
  double _gap = 0;
  bool _active = false;

  void _handleMotion() {
    if (gap == _gap && active == _active) return;
    _gap = gap;
    _active = active;
    final viewport = parent;
    if (viewport case final RefreshViewport host) {
      host.markNeedsRefreshLayout();
    } else {
      viewport?.markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _subscribe();
  }

  /// 同帧移接时可能先挂新节点再卸旧节点。只有当前指示器能撤销这份订阅。
  void _subscribe() {
    if (_motion._onRefresh == null) return;
    _motion._indicator?._unsubscribe();
    _motion._indicator = this;
    _motion.position.addEdgeParticipant(_motion);
    _motion.snapshot.addListener(_handleMotion);
  }

  void _unsubscribe() {
    if (_motion._indicator != this) return;
    _motion._indicator = null;
    _motion.position.removeEdgeParticipant(_motion);
    _motion.snapshot.removeListener(_handleMotion);
  }

  @override
  void detach() {
    _unsubscribe();
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final visible = gap - _motion.position.pixels;
    if (!active || (movesContent && visible <= 0)) {
      _clip.layer = null;
      return;
    }
    if (!movesContent) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    final direction = _motion.position.axisDirection;
    final strip = switch (direction) {
      .down => Rect.fromLTWH(0, 0, size.width, visible),
      .up => Rect.fromLTWH(0, size.height - visible, size.width, visible),
      .right => Rect.fromLTWH(0, 0, visible, size.height),
      .left => Rect.fromLTWH(size.width - visible, 0, visible, size.height),
    };
    _clip.layer = context.pushClipRect(needsCompositing, offset, strip, super.paint, oldLayer: _clip.layer);
  }
}
