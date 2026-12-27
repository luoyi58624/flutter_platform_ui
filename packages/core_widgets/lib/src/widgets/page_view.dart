import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent, SemanticsAction;

import '../../flutter_widgets.dart';
import '../cores/div/index.dart' show Div;
import '../cores/scroll/internal/drag_relay.dart' show ChainedDrag, RelayDrag, openDrag, registerDragOpener;
import '../cores/scroll/viewport.dart' show ElViewport;
import '../events/event.dart' show Event, EventConfig;
import '../cores/div/event/index.dart' show DragEventDetails;

/// 由 [Event] 识别拖动、沿用分页控制器与吸附物理的分页视图。
///
/// 同轴分页或 Scroll 仅在起手已贴边时让祖先接管，途中撞边界不换层；
/// 选层规则与 Scroll 共用，中间层也贴边时继续交给更外层。
/// 拖动位移经过上方 NestedScroll 的协作方，可与折叠头、滑动关闭的面板衔接。
/// 页面状态保留沿用官方 AutomaticKeepAliveClientMixin 与 PageStorage。
/// 翻页过程中不屏蔽页面内容的指针输入，允许直接操作页内滚动。

class PageView extends StatefulWidget {
  PageView({
    super.key,
    this.scrollDirection = .horizontal,
    this.reverse = false,
    this.controller,
    this.physics,
    this.pageSnapping = true,
    this.onPageChanged,
    List<Widget> children = const [],
    this.dragStartBehavior = .start,
    this.allowImplicitScrolling = false,
    this.restorationId,
    this.clipBehavior = .hardEdge,
    this.scrollBehavior,
    this.padEnds = true,
    this.hitTestBehavior = .opaque,
  }) : childrenDelegate = SliverChildListDelegate(children);

  /// 通过索引按需创建页面。
  PageView.builder({
    super.key,
    this.scrollDirection = .horizontal,
    this.reverse = false,
    this.controller,
    this.physics,
    this.pageSnapping = true,
    this.onPageChanged,
    required NullableIndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
    int? itemCount,
    this.dragStartBehavior = .start,
    this.allowImplicitScrolling = false,
    this.restorationId,
    this.clipBehavior = .hardEdge,
    this.scrollBehavior,
    this.padEnds = true,
    this.hitTestBehavior = .opaque,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       );

  final Axis scrollDirection;
  final bool reverse, pageSnapping, allowImplicitScrolling, padEnds;
  final PageController? controller;
  final ScrollPhysics? physics;
  final ValueChanged<int>? onPageChanged;
  final SliverChildDelegate childrenDelegate;
  final DragStartBehavior dragStartBehavior;
  final String? restorationId;
  final Clip clipBehavior;
  final ScrollBehavior? scrollBehavior;
  final HitTestBehavior hitTestBehavior;

  ScrollCacheExtent get scrollCacheExtent => ScrollCacheExtent.viewport(allowImplicitScrolling ? 1 : 0);

  @override
  State<PageView> createState() => _PageState();
}

class _PageState extends State<PageView> {
  late int _lastPage;
  late final _controller = _PageController(() => mounted ? context : null)..bind(widget.controller);
  DragEventDetails? _down;
  ScrollHoldController? _hold;
  Drag? _drag;
  double _startDelta = 0;

  // 只读取当前分页自己的代理控制器，外部控制器可以同时挂在其他分页上。
  ScrollPosition? get _draggable {
    final position = _controller.positions.singleOrNull;
    if (position == null || !position.hasContentDimensions) return null;
    return position.physics.shouldAcceptUserOffset(position) ? position : null;
  }

  @override
  void initState() {
    super.initState();
    _lastPage = _controller.initialPage;
  }

  /// 按下先暂停惯性。接力期间的次指不能让祖先重新 hold 已接收拖动的位置。
  void _holdDrag(DragEventDetails event) {
    if (_drag != null) {
      event.eagerGesture();
      return;
    }
    final position = _draggable;
    if (position == null || _hold != null) return;
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    if (settings?.touchSlop != null) event.setDragStartDistance(computeHitSlop(event.pointerEvent.kind, settings));
    _down = event;
    _hold = position.hold(() {
      _hold = null;
      _down = null;
    });
  }

  /// 未越过阈值或已让出认领时没有 DragEnd，也要恢复吸附。
  void _releaseHold(int pointer) {
    if (_down?.pointer == pointer) _hold?.cancel();
  }

  double _primary(Offset value) => widget.scrollDirection == .horizontal ? value.dx : value.dy;
  Offset _onAxis(double value) => widget.scrollDirection == .horizontal ? Offset(value, 0) : Offset(0, value);

  /// 起拖当帧按物理手指方向锁定目标，不能等下一次可能已经反向的 Update。
  void _startDrag(DragEventDetails event) {
    final position = _draggable;
    final down = _down;
    if (position == null || (down != null && down.pointer != event.pointer) || !event.eagerGesture()) return;
    _startDelta = down == null ? 0 : _primary(event.globalPosition - down.globalPosition);
    final start = widget.dragStartBehavior == .down && down != null ? down : event;
    _drag = RelayDrag(
      origin: position,
      host: () => mounted ? context : null,
      alive: () => mounted,
      start: DragStartDetails(
        sourceTimeStamp: start.timeStamp,
        globalPosition: start.globalPosition,
        localPosition: start.localPosition,
        kind: start.pointerEvent.kind,
      ),
      onCancelled: () => _drag = null,
      openOwn: (details, cancel) => openDrag(position, details, cancel),
      onPassed: () => _hold?.cancel(),
      moved: _startDelta,
    );
    // .start 只建立基线；.down 还需补交按下到越阈之间的位移。
    if (start == down) _move(event, _startDelta);
  }

  void _updateDrag(DragEventDetails event) => _move(event, event.remainingPrimaryDelta(widget.scrollDirection));

  void _move(DragEventDetails event, double delta) {
    if (delta == 0) return;
    _drag?.update(
      DragUpdateDetails(
        sourceTimeStamp: event.timeStamp,
        delta: _onAxis(delta),
        primaryDelta: delta,
        globalPosition: event.globalPosition,
        localPosition: event.localPosition,
        kind: event.pointerEvent.kind,
      ),
    );
  }

  /// 速度由事件引擎采样，分页物理仍决定是否允许惯性以及速度上限。
  void _endDrag(DragEventDetails event) {
    final drag = _drag;
    if (drag == null) return;
    final physics = _controller.positions.singleOrNull?.physics;
    final speed = event.primaryVelocity ?? 0;
    final distance = (_startDelta + _primary(event.dragOffset)).abs();
    final velocity = physics != null && distance > physics.minFlingDistance && speed.abs() > physics.minFlingVelocity
        ? speed.clamp(-physics.maxFlingVelocity, physics.maxFlingVelocity).toDouble()
        : 0.0;
    drag.end(
      DragEndDetails(
        velocity: velocity == 0 ? Velocity.zero : Velocity(pixelsPerSecond: _onAxis(velocity)),
        primaryVelocity: velocity,
        globalPosition: event.globalPosition,
        localPosition: event.localPosition,
      ),
    );
  }

  void _cancelDrag([PointerEvent? _]) {
    _hold?.cancel();
    _drag?.cancel();
  }

  @override
  void didUpdateWidget(PageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollDirection != widget.scrollDirection || oldWidget.reverse != widget.reverse) _cancelDrag();
    _controller.bind(widget.controller);
  }

  @override
  void dispose() {
    _cancelDrag();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final behavior = widget.scrollBehavior ?? ScrollConfiguration.of(context);
    final horizontal = widget.scrollDirection == Axis.horizontal;
    final direction = getAxisDirectionFromAxisReverseAndDirectionality(context, widget.scrollDirection, widget.reverse);
    final physics = widget.physics ?? behavior.getScrollPhysics(context);
    return Div(
      event: Event(
        behavior: .deferToChild,
        config: EventConfig(dragDevices: behavior.dragDevices),
        onPointerUp: (event) => _releaseHold(event.pointer),
        onPointerCancel: (event) => _releaseHold(event.pointer),
        onPointerPanZoomEnd: (event) => _releaseHold(event.pointer),
        onDragDown: _holdDrag,
        onHorizontalDragStart: horizontal ? _startDrag : null,
        onHorizontalDragUpdate: horizontal ? _updateDrag : null,
        onHorizontalDragEnd: horizontal ? _endDrag : null,
        onHorizontalDragCancel: horizontal ? _cancelDrag : null,
        onVerticalDragStart: horizontal ? null : _startDrag,
        onVerticalDragUpdate: horizontal ? null : _updateDrag,
        onVerticalDragEnd: horizontal ? null : _endDrag,
        onVerticalDragCancel: horizontal ? null : _cancelDrag,
      ),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (event) {
          if (event.metrics case PageMetrics(:final page?) when event.depth == 0) {
            final index = page.round();
            if (_lastPage != index) {
              _lastPage = index;
              widget.onPageChanged?.call(index);
            }
          }
          return false;
        },
        child: Scrollable(
          controller: _controller,
          axisDirection: direction,
          dragStartBehavior: widget.dragStartBehavior,
          restorationId: widget.restorationId,
          hitTestBehavior: widget.hitTestBehavior,
          // 保留辅助功能的翻页动作，物理输入只经 Event。
          scrollBehavior: behavior.copyWith(dragDevices: const <PointerDeviceKind>{}),
          physics: _PagePhysics(
            widget.allowImplicitScrolling,
            parent: widget.pageSnapping ? const PageScrollPhysics().applyTo(physics) : physics,
          ),
          viewportBuilder: (context, offset) => ElViewport(
            axisDirection: direction,
            dragDevices: behavior.dragDevices,
            offset: offset,
            clipBehavior: widget.clipBehavior,
            hitTestBehavior: widget.hitTestBehavior,
            scrollCacheExtent: widget.scrollCacheExtent,
            slivers: [
              SliverFillViewport(
                viewportFraction: _controller.viewportFraction,
                delegate: widget.childrenDelegate,
                padEnds: widget.padEnds,
                allowImplicitScrolling: widget.allowImplicitScrolling,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PagePhysics extends ScrollPhysics {
  const _PagePhysics(this.allowImplicitScrolling, {super.parent});

  @override
  final bool allowImplicitScrolling;

  @override
  _PagePhysics applyTo(ScrollPhysics? ancestor) => _PagePhysics(allowImplicitScrolling, parent: buildParent(ancestor));
}

// 与调用方共享官方分页位置，只代理位置创建时的上下文。
class _PageController extends PageController {
  _PageController(this._host);

  /// 分页视图的上下文，卸载后为 null；协作链从这里向上查找。
  final BuildContext? Function() _host;
  PageController? _user;
  final _contexts = Expando<_PointerContext>();

  @override
  int get initialPage => _user?.initialPage ?? super.initialPage;
  @override
  bool get keepPage => _user?.keepPage ?? super.keepPage;
  @override
  double get viewportFraction => _user?.viewportFraction ?? super.viewportFraction;

  void bind(PageController? next) {
    if (identical(_user, next)) return;
    final previous = _user;
    _user = next;
    for (final position in positions.toList()) {
      previous?.detach(position);
      // 重新应用官方 viewportFraction，移除外部控制器时也恢复默认整页宽度。
      super.detach(position);
      super.attach(position);
      next?.attach(position);
    }
  }

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) {
    // 重挂会以旧位置重建，官方 absorb 要求前后上下文是同一实例。
    final input = _contexts[context] ??= _PointerContext(context);
    return _user?.createScrollPosition(physics, input, oldPosition) ??
        super.createScrollPosition(physics, input, oldPosition);
  }

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    _user?.attach(position);
    // 自己起手和内层接力过来的拖动都从这里开始，位移先过上方的协作方再交给官方分页位置。
    registerDragOpener(position, (start, onCancelled) {
      final host = _host();
      return host == null ? position.drag(start, onCancelled) : ChainedDrag.open(position, host, start, onCancelled);
    });
  }

  @override
  void detach(ScrollPosition position) {
    registerDragOpener(position, null);
    _user?.detach(position);
    super.detach(position);
  }
}

// 官方活动仍管理拖动与惯性，仅阻止它们把页面内容从命中测试中移除。
class _PointerContext implements ScrollContext {
  _PointerContext(this.delegate);
  final ScrollContext delegate;

  @override
  void setIgnorePointer(bool value) => delegate.setIgnorePointer(false);
  @override
  BuildContext? get notificationContext => delegate.notificationContext;
  @override
  BuildContext get storageContext => delegate.storageContext;
  @override
  TickerProvider get vsync => delegate.vsync;
  @override
  AxisDirection get axisDirection => delegate.axisDirection;
  @override
  double get devicePixelRatio => delegate.devicePixelRatio;
  @override
  void setCanDrag(bool value) => delegate.setCanDrag(value);

  @override
  void setSemanticsActions(Set<SemanticsAction> actions) => delegate.setSemanticsActions(actions);
  @override
  void saveOffset(double offset) => delegate.saveOffset(offset);
}
