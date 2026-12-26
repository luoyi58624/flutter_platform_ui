import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent, SemanticsAction;

import '../../flutter_widgets.dart';
import '../events/event.dart' show Event;
import '../cores/div/index.dart' show Div;
import '../cores/scroll/internal/drag_relay.dart' show ChainedDrag, RelayDrag, openDrag, registerDragOpener;
import '../cores/scroll/viewport.dart' show ElViewport;

/// 使用官方手势、控制器和分页物理的分页视图。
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
  late DragGestureRecognizer _recognizer = _createRecognizer();
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _canceled = false;
  ScrollHoldController? _hold;
  Drag? _drag;

  // 只读取当前分页自己的代理控制器，外部控制器可以同时挂在其他分页上。
  ScrollPosition? get _position => _controller.positions.singleOrNull;

  @override
  void initState() {
    super.initState();
    _lastPage = _controller.initialPage;
  }

  DragGestureRecognizer _createRecognizer() =>
      widget.scrollDirection == Axis.horizontal ? HorizontalDragGestureRecognizer() : VerticalDragGestureRecognizer();

  void _start(int pointer, Offset origin) {
    if (_pointer != null) return;
    _pointer = pointer;
    _origin = origin;
    _canceled = false;
  }

  bool _canDrag(PointerEvent event) {
    // 次指针不能让祖先重新 hold 已交接的位置，也不能重置主指针的归属。
    if (event.pointer != _pointer) return false;
    final position = _position;
    return position != null && position.hasContentDimensions && position.physics.shouldAcceptUserOffset(position);
  }

  void _configure(DragGestureRecognizer recognizer) {
    final behavior = widget.scrollBehavior ?? ScrollConfiguration.of(context);
    final physics = widget.physics ?? behavior.getScrollPhysics(context);
    recognizer
      ..onDown = (_) {
        _hold = _position?.hold(() => _hold = null);
      }
      ..onStart = (details) {
        final position = _position;
        if (position == null) return;
        // 官方识别器胜出后按起手方向选层，规则与 Scroll 共用；之后全部输入都交给同一个 Drag。
        final moved = details.globalPosition - _origin;
        _drag = RelayDrag(
          origin: position,
          host: () => mounted ? context : null,
          alive: () => mounted,
          start: details,
          onCancelled: () => _drag = null,
          openOwn: (start, onCancelled) => openDrag(position, start, onCancelled),
          // 让给祖先或未起拖就结束时，释放按下时的 hold，页面回到吸附位置。
          onPassed: () => _hold?.cancel(),
          moved: widget.scrollDirection == Axis.horizontal ? moved.dx : moved.dy,
        );
      }
      ..onUpdate = (details) {
        _drag?.update(details);
      }
      ..onEnd = (details) {
        if (_canceled) {
          _drag?.cancel();
        } else {
          _drag?.end(details);
        }
      }
      ..onCancel = _cancelDrag
      ..minFlingDistance = physics.minFlingDistance
      ..minFlingVelocity = physics.minFlingVelocity
      ..maxFlingVelocity = physics.maxFlingVelocity
      ..velocityTrackerBuilder = behavior.velocityTrackerBuilder(context)
      ..dragStartBehavior = widget.dragStartBehavior
      ..multitouchDragStrategy = behavior.getMultitouchDragStrategy(context)
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..supportedDevices = behavior.dragDevices;
  }

  void _cancelDrag() {
    _hold?.cancel();
    _drag?.cancel();
  }

  void _end(int pointer) {
    if (_pointer == pointer) _pointer = null;
  }

  @override
  void didUpdateWidget(PageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pointer != null &&
        (oldWidget.scrollDirection != widget.scrollDirection || oldWidget.reverse != widget.reverse)) {
      _cancelDrag();
      _end(_pointer!);
    }
    if (widget.scrollDirection != oldWidget.scrollDirection) {
      _recognizer.dispose();
      _recognizer = _createRecognizer();
    }
    _controller.bind(widget.controller);
  }

  @override
  void dispose() {
    _cancelDrag();
    _recognizer.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _configure(_recognizer);
    final behavior = widget.scrollBehavior ?? ScrollConfiguration.of(context);
    final direction = getAxisDirectionFromAxisReverseAndDirectionality(context, widget.scrollDirection, widget.reverse);
    final physics = widget.physics ?? behavior.getScrollPhysics(context);
    return Div(
      event: Event(
        behavior: .deferToChild,
        onPointerDown: (details) {
          final event = details.originalEvent as PointerDownEvent;
          _start(event.pointer, event.position);
          if (_canDrag(event)) _recognizer.addPointer(event);
        },
        onPointerUp: (event) => _end(event.pointer),
        onPointerCancel: (event) {
          if (event.pointer == _pointer) _canceled = true;
          _end(event.pointer);
        },
        onPointerPanZoomStart: (details) {
          final event = details.originalEvent as PointerPanZoomStartEvent;
          _start(event.pointer, event.position);
          if (_canDrag(event)) _recognizer.addPointerPanZoom(event);
        },
        onPointerPanZoomEnd: (event) => _end(event.pointer),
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
          // 保留辅助功能的翻页动作，物理指针只由外层识别器接管。
          scrollBehavior: behavior.copyWith(dragDevices: const <PointerDeviceKind>{}),
          physics: _PagePhysics(
            widget.allowImplicitScrolling,
            parent: widget.pageSnapping ? const PageScrollPhysics().applyTo(physics) : physics,
          ),
          viewportBuilder: (context, offset) => ElViewport(
            axisDirection: direction,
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
