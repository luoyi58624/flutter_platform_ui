import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' as flutter show Semantics;

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style;
import '../../component/index.dart';
import '../../../events/event.dart' show Event;
import '../../div/index.dart' show Div;
import '../position.dart' show ScrollHostController, ScrollHostPhysics, ScrollHostPointers, ScrollHostPosition;
import '../scrollbar/scrollbar.dart';
import '../viewport.dart' show ElViewport, ScrollOffsetRelay, ScrollViewport;

/// 用横纵两个滚动偏移构建唯一视口。
typedef TwoAxisViewportBuilder = Widget Function(
  BuildContext context,
  ViewportOffset vertical,
  ViewportOffset horizontal,
);

/// 单视口双轴滚动：一个视口同时读取横纵两个滚动位置，不嵌套第二个滚动容器。
///
/// 手势、惯性、键盘与语义交给官方 `TwoDimensionalScrollable`，它只负责两个方向的输入和位置；
/// 内容只有 [viewportBuilder] 返回的那一个视口，按两个偏移自行决定挂载与摆放哪些内容，
/// 因此两个方向都可以只处理视口内的部分。
///
/// 滚动位置沿用 Scroll 的实现，嵌套接力、平滑滚轮与平台滚动条的表现一致。
class TwoAxisScroll extends StatefulWidget {
  /// 创建由 [viewportBuilder] 提供视口的双轴滚动。
  const TwoAxisScroll({
    super.key,
    this.horizontalController,
    this.verticalController,
    this.physics,
    this.scrollbars = true,
    this.scrollbar,
    this.viewportPlacesScrollbars = false,
    this.viewportDecorator,
    required TwoAxisViewportBuilder this.viewportBuilder,
  }) : slivers = null,
       contentWidth = null,
       widthListenable = null,
       scrollCacheExtent = null;

  /// 创建纵向排列 [slivers] 的双轴滚动：Sliver 按内容宽度排版，横向位置只平移画面。
  const TwoAxisScroll.sliver({
    super.key,
    this.horizontalController,
    this.verticalController,
    this.physics,
    this.scrollbars = true,
    this.scrollbar,
    required double Function(double viewportWidth) this.contentWidth,
    this.widthListenable,
    this.scrollCacheExtent,
    this.viewportDecorator,
    required List<Widget> this.slivers,
  }) : viewportBuilder = null,
       viewportPlacesScrollbars = false;

  /// 横向滚动位置，缺省由内部持有。
  final ScrollController? horizontalController;

  /// 纵向滚动位置，缺省由内部持有。
  final ScrollController? verticalController;

  /// 两个方向共用的滚动物理，缺省读取环境 ScrollConfiguration。
  final ScrollPhysics? physics;

  /// 是否允许安装滚动条，关闭时不读取组件预设。
  final bool scrollbars;

  /// 两个方向共用的滚动条策略，未指定时使用最近的组件预设。
  final Scrollbar? scrollbar;

  /// 两条滚动条是否交给视口自己摆放。
  ///
  /// 视口里只有一部分区域滚动时（例如表格钉住表头与合计行，只有数据区滚动）设为 true，
  /// 并在视口内把两个方向的 [TwoAxisScrollbar] 各自排在那块区域上，滚动条的轨道就只覆盖它。
  /// 为 false 时滚动条覆盖整个视口。
  final bool viewportPlacesScrollbars;

  /// 用两个偏移构建视口；视口负责向两个偏移上报视口尺寸与内容范围。
  final TwoAxisViewportBuilder? viewportBuilder;

  /// 在两个滚动偏移共用的视口外包装固定布局，含义同 Scroll.viewportDecorator。
  ///
  /// 包装处位于 Sliver 横向平移之外，固定装饰不会随正文滚动。
  /// 包装内容自动接入滚动语义；固定装饰可用 Flutter 原生 Semantics 的 tagForChildren
  /// 添加 [RenderViewport.excludeFromScrolling]，标记层保持默认的 `container: false`。
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  /// 纵向滚动的 Sliver。
  final List<Widget>? slivers;

  /// 布局期按视口宽度给出内容宽度；结果小于视口时按视口宽度铺满。
  final double Function(double viewportWidth)? contentWidth;

  /// [contentWidth] 依赖的值变化时通知重新求宽，例如编辑器在行布局后更新最长行宽。
  final Listenable? widthListenable;

  /// Sliver 视口的预布局范围，含义同 Scroll.scrollCacheExtent。
  final ScrollCacheExtent? scrollCacheExtent;

  @override
  State<TwoAxisScroll> createState() => _TwoAxisScrollState();
}

class _TwoAxisScrollState extends State<TwoAxisScroll> {
  final _horizontal = ScrollHostController();
  final _vertical = ScrollHostController();
  final _horizontalPointers = ScrollHostPointers();
  final _verticalPointers = ScrollHostPointers();
  final _verticalBar = _ScrollbarLink();
  final _horizontalBar = _ScrollbarLink();
  final _viewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _horizontal.bind(widget.horizontalController);
    _vertical.bind(widget.verticalController);
  }

  @override
  void didUpdateWidget(TwoAxisScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    _horizontal.bind(widget.horizontalController);
    _vertical.bind(widget.verticalController);
  }

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  Widget _buildViewport(BuildContext context, ViewportOffset vertical, ViewportOffset horizontal) {
    final builder = widget.viewportBuilder;
    final viewport = builder != null
        ? builder(context, vertical, horizontal)
        : ElViewport(
            offset: vertical,
            scrollCacheExtent: widget.scrollCacheExtent,
            dragDevices: ScrollConfiguration.of(context).dragDevices,
            slivers: [
              for (final sliver in widget.slivers!)
                _SliverCrossAxisPan(
                  horizontal: horizontal,
                  contentWidth: widget.contentWidth!,
                  listenable: widget.widthListenable,
                  child: sliver,
                ),
            ],
          );
    final decorator = widget.viewportDecorator;
    return decorator == null
        ? viewport
        : flutter.Semantics(tagForChildren: RenderViewport.useTwoPaneSemantics, child: decorator(context, viewport));
  }

  /// 滚轮信号先交给位移更大的方向，另一个方向兜底；Shift 换轴由滚动位置自己解析。
  void _handlePointerSignal(PointerSignalEvent event, ScrollHostPosition vertical, ScrollHostPosition horizontal) {
    final delta = event is PointerScrollEvent ? event.scrollDelta : Offset.zero;
    final horizontalFirst = delta.dx.abs() > delta.dy.abs();
    final first = horizontalFirst ? horizontal : vertical;
    if (!first.handlePointerSignal(event)) (horizontalFirst ? vertical : horizontal).handlePointerSignal(event);
  }

  /// 由视口摆放的滚动条不在滚动宿主的祖先链上，把对应方向的滚动通知转交给它。
  bool _relayToScrollbar(Notification notification) {
    final metrics = switch (notification) {
      ScrollNotification(depth: 0, :final metrics) => metrics,
      ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
      _ => null,
    };
    if (metrics != null) {
      final target = (metrics.axis == Axis.vertical ? _verticalBar : _horizontalBar).key.currentContext;
      if (target != null) notification.dispatch(target);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    final physics = ScrollHostPhysics(parent: widget.physics);
    final bar = widget.scrollbars
        ? widget.scrollbar ?? ComponentProvider.of(context).scrollbarBuilder?.call(context)
        : null;
    final placed = widget.viewportBuilder != null && widget.viewportPlacesScrollbars;
    Widget scroll = TwoDimensionalScrollable(
      key: _viewKey,
      horizontalDetails: ScrollableDetails.horizontal(controller: _horizontal, physics: physics),
      verticalDetails: ScrollableDetails.vertical(controller: _vertical, physics: physics),
      viewportBuilder: (context, verticalOffset, horizontalOffset) {
        final vertical = verticalOffset as ScrollHostPosition;
        final horizontal = horizontalOffset as ScrollHostPosition;
        // 选区、拖放沿父链查找滚动视口；Sliver 视口自己就是纵向视口，自建视口两个方向都由端口代表。
        Widget content = _buildViewport(context, verticalOffset, horizontalOffset);
        if (widget.viewportBuilder != null) {
          content = _ScrollAxisPort(position: vertical, dragDevices: behavior.dragDevices, child: content);
        }
        content = Div(
          event: Event(
            onPointerSignal: (e) => _handlePointerSignal(e.pointerEvent as PointerSignalEvent, vertical, horizontal),
            behavior: .deferToChild,
          ),
          child: _ScrollAxisPort(position: horizontal, dragDevices: behavior.dragDevices, child: content),
        );
        content = _TwoAxisScrollScope(
          vertical: (_verticalBar, _vertical),
          horizontal: (_horizontalBar, _horizontal),
          scrollbar: placed ? bar : null,
          // 视口里的内容继续使用外面的滚动配置。
          child: ScrollConfiguration(behavior: behavior, child: content),
        );
        return content;
      },
    );
    if (placed && bar != null) {
      scroll = NotificationListener<Notification>(onNotification: _relayToScrollbar, child: scroll);
    }
    // 两条滚动条都由这里安装，内部的官方 Scrollable 不再按滚动配置各自再装一条。
    scroll = ScrollConfiguration(behavior: behavior.copyWith(scrollbars: false), child: scroll);
    scroll = Div(
      event: Event(
        onPointerDown: (event) => _down(event.pointer, event.globalPosition),
        onPointerUp: (event) => _up(event.pointer),
        onPointerCancel: (event) => _cancel(event.pointer),
        onPointerPanZoomStart: (event) => _down(event.pointer, event.globalPosition),
        onPointerPanZoomEnd: (event) => _up(event.pointer),
        behavior: .deferToChild,
      ),
      child: scroll,
    );
    if (bar == null || placed) return scroll;
    // 两个方向的滚动通知都从视口外发出，层数相同，滚动条按方向区分。
    scroll = bar.build(context, scroll, ScrollableDetails.vertical(controller: _vertical));
    return bar.build(context, scroll, ScrollableDetails.horizontal(controller: _horizontal));
  }

  void _down(int pointer, Offset position) {
    _horizontalPointers.down(pointer, position, _horizontal);
    _verticalPointers.down(pointer, position, _vertical);
  }

  void _up(int pointer) {
    _horizontalPointers.up(pointer, _horizontal);
    _verticalPointers.up(pointer, _vertical);
  }

  void _cancel(int pointer) {
    _horizontalPointers.cancel(pointer, _horizontal);
    _verticalPointers.cancel(pointer, _vertical);
  }
}

/// 视口摆放的滚动条与滚动宿主之间的连接。
class _ScrollbarLink {
  /// 滚动条内部接收滚动通知的节点。
  final key = GlobalKey();
}

class _TwoAxisScrollScope extends InheritedWidget {
  const _TwoAxisScrollScope({
    required this.vertical,
    required this.horizontal,
    required this.scrollbar,
    required super.child,
  });

  final (_ScrollbarLink, ScrollController) vertical;
  final (_ScrollbarLink, ScrollController) horizontal;
  final Scrollbar? scrollbar;

  @override
  bool updateShouldNotify(_TwoAxisScrollScope oldWidget) =>
      scrollbar != oldWidget.scrollbar || vertical != oldWidget.vertical || horizontal != oldWidget.horizontal;
}

/// 由视口摆放的滚动条，见 [TwoAxisScroll.viewportPlacesScrollbars]。
///
/// 视口把它排在这个方向真正滚动的那块区域上，尺寸等于该区域，滚动条贴在区域的右边缘或下边缘；
/// 滚动条浮在内容上方，其余位置穿透给正文。
class TwoAxisScrollbar extends StatelessWidget {
  /// 创建 [axis] 方向的滚动条。
  const TwoAxisScrollbar({super.key, required this.axis});

  /// 滚动方向。
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_TwoAxisScrollScope>();
    final scrollbar = scope?.scrollbar;
    if (scope == null || scrollbar == null || scrollbar is NoScrollbar) {
      return const Div(style: Style(width: 0, height: 0));
    }
    final vertical = axis == Axis.vertical;
    final (link, controller) = vertical ? scope.vertical : scope.horizontal;
    final bar = scrollbar.build(
      context,
      Div(
        key: link.key,
        style: Style(width: '100%', height: '100%'),
      ),
      vertical
          ? ScrollableDetails.vertical(controller: controller)
          : ScrollableDetails.horizontal(controller: controller),
    );
    return _ScrollbarBox(
      // 转交进来的滚动通知到此为止，不再向外重复冒泡。
      child: NotificationListener<Notification>(
        onNotification: (notification) =>
            notification is ScrollNotification || notification is ScrollMetricsNotification,
        child: bar,
      ),
    );
  }
}

class _ScrollbarBox extends SingleChildRenderObjectWidget {
  const _ScrollbarBox({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrollbarBox();
}

class _RenderScrollbarBox extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    bool overTrack = false;
    bool overHoverRegion = false;
    void visit(RenderObject node) {
      if (overTrack || overHoverRegion) return;
      if (node is RenderCustomPaint) {
        final painter = node.foregroundPainter;
        if (painter is ScrollbarPainter) {
          final local = node.globalToLocal(position, ancestor: this);
          overTrack = painter.hitTest(local) ?? false;
          overHoverRegion = painter.hitTestInteractive(local, PointerDeviceKind.mouse, forHover: true);
          return;
        }
      }
      node.visitChildren(visit);
    }

    visitChildren(visit);
    if (overTrack) return super.hitTest(result, position: position);
    // 隐藏的滑块也要收到悬停事件，同时放行正文的点击。
    if (overHoverRegion) super.hitTest(result, position: position);
    return false;
  }
}

/// 把一个方向的滚动位置以 [ScrollViewport] 的身份挂进渲染树，自身不滚动也不改变布局。
class _ScrollAxisPort extends SingleChildRenderObjectWidget {
  const _ScrollAxisPort({required this.position, required this.dragDevices, required super.child});

  final ScrollPosition position;
  final Set<PointerDeviceKind> dragDevices;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrollAxisPort(position, dragDevices);

  @override
  void updateRenderObject(BuildContext context, _RenderScrollAxisPort renderObject) {
    renderObject
      ..position = position
      ..effectiveContentDragDevices = dragDevices;
  }
}

class _RenderScrollAxisPort extends RenderProxyBox implements ScrollViewport {
  _RenderScrollAxisPort(this._position, this.effectiveContentDragDevices);

  final _relay = ScrollOffsetRelay();

  ScrollPosition _position;

  @override
  ScrollPosition get position => _position;

  set position(ScrollPosition value) {
    final previous = _position;
    if (identical(previous, value)) return;
    final previousPixels = previous.hasPixels ? previous.pixels : null;
    if (attached) previous.removeListener(_relay.notify);
    _position = value;
    if (attached) value.addListener(_relay.notify);
    // 依赖变化时新位置可能继承旧偏移。双轴视口也只在换绑改变偏移时通知选区等监听方。
    final pixels = value.hasPixels ? value.pixels : null;
    if (pixels != previousPixels) _relay.notify();
  }

  @override
  Set<PointerDeviceKind> effectiveContentDragDevices;

  @override
  Listenable get scrollOffsetListenable => _relay;

  @override
  Axis get axis => _position.axis;

  @override
  AxisDirection get axisDirection => _position.axisDirection;

  @override
  Rect get contentViewportRect => Offset.zero & size;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position.addListener(_relay.notify);
  }

  @override
  void detach() {
    _position.removeListener(_relay.notify);
    super.detach();
  }

  @override
  void dispose() {
    _relay.dispose();
    super.dispose();
  }

  @override
  bool dispatchSelectionPointerSignal(PointerSignalEvent event) {
    final position = _position;
    if (position is! ScrollHostPosition) return false;
    if (event is PointerScrollInertiaCancelEvent) {
      position.cancelPointerScroll();
      return true;
    }
    return event is PointerScrollEvent && position.handlePointerSignal(event);
  }

  @override
  double applySelectionAutoScrollDelta(double delta) {
    final position = _position;
    if (!position.hasPixels || !position.hasContentDimensions) return 0;
    final target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    final applied = target - position.pixels;
    if (applied.abs() <= precisionErrorTolerance) return 0;
    position.jumpTo(target);
    return applied;
  }

  /// 后代请求露出时，沿本方向把目标矩形移进视口，再交给祖先继续处理。
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    final position = _position;
    if (descendant != null && position.hasPixels && position.hasContentDimensions) {
      final bounds = MatrixUtils.transformRect(descendant.getTransformTo(this), rect ?? descendant.paintBounds);
      final vertical = axis == Axis.vertical;
      final start = vertical ? bounds.top : bounds.left;
      final end = vertical ? bounds.bottom : bounds.right;
      final extent = vertical ? size.height : size.width;
      // 目标比视口还长时对齐起点。
      final shift = start < 0 || end - start > extent ? start : (end > extent ? end - extent : 0.0);
      final target = (position.pixels + shift).clamp(position.minScrollExtent, position.maxScrollExtent);
      if ((target - position.pixels).abs() > precisionErrorTolerance) {
        position.moveTo(target, duration: duration, curve: curve);
      }
    }
    super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve);
  }
}

/// 让 Sliver 按内容宽度排版，并按横向偏移平移绘制与命中；视口本身保持原宽。
class _SliverCrossAxisPan extends SingleChildRenderObjectWidget {
  const _SliverCrossAxisPan({
    required this.horizontal,
    required this.contentWidth,
    this.listenable,
    required super.child,
  });

  final ViewportOffset horizontal;
  final double Function(double viewportWidth) contentWidth;
  final Listenable? listenable;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverCrossAxisPan(horizontal, contentWidth, listenable);

  @override
  void updateRenderObject(BuildContext context, _RenderSliverCrossAxisPan renderObject) {
    renderObject
      ..horizontal = horizontal
      ..contentWidth = contentWidth
      ..listenable = listenable;
  }
}

class _RenderSliverCrossAxisPan extends RenderProxySliver {
  _RenderSliverCrossAxisPan(this._horizontal, this._contentWidth, this._listenable);

  ViewportOffset _horizontal;

  set horizontal(ViewportOffset value) {
    if (identical(_horizontal, value)) return;
    if (attached) _horizontal.removeListener(_panned);
    _horizontal = value;
    if (attached) value.addListener(_panned);
    markNeedsLayout();
  }

  double Function(double viewportWidth) _contentWidth;

  set contentWidth(double Function(double viewportWidth) value) {
    if (identical(_contentWidth, value)) return;
    _contentWidth = value;
    markNeedsLayout();
  }

  Listenable? _listenable;

  set listenable(Listenable? value) {
    if (identical(_listenable, value)) return;
    if (attached) _listenable?.removeListener(_widthChanged);
    _listenable = value;
    if (attached) value?.addListener(_widthChanged);
    markNeedsLayout();
  }

  bool _relayoutScheduled = false;
  bool _layingOut = false;

  double get _pan => _horizontal.hasPixels ? _horizontal.pixels : 0;

  void _panned() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void _widthChanged() {
    // 子树布局中得出的新宽度由本轮 performLayout 复核，不需要另排布局。
    if (_layingOut) return;
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      markNeedsLayout();
      return;
    }
    if (_relayoutScheduled) return;
    _relayoutScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _relayoutScheduled = false;
      if (attached) markNeedsLayout();
    });
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _horizontal.addListener(_panned);
    _listenable?.addListener(_widthChanged);
  }

  @override
  void detach() {
    _horizontal.removeListener(_panned);
    _listenable?.removeListener(_widthChanged);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    final viewportWidth = constraints.crossAxisExtent;
    double resolve() => math.max(_contentWidth(viewportWidth), viewportWidth);
    var width = resolve();
    if (child == null) {
      geometry = SliverGeometry.zero;
    } else {
      _layingOut = true;
      try {
        // 内容宽度可能在子树布局中才测出（例如编辑器的最长行），同一轮按新宽度再排，最多补两次。
        for (var pass = 0; pass < 3; pass++) {
          child.layout(constraints.copyWith(crossAxisExtent: width), parentUsesSize: true);
          final next = resolve();
          if ((next - width).abs() <= precisionErrorTolerance) break;
          width = next;
        }
      } finally {
        _layingOut = false;
      }
      geometry = child.geometry;
    }
    // 横向只平移画面，偏移被修正时重绘即可，不需要重新布局。
    _horizontal
      ..applyViewportDimension(viewportWidth)
      ..applyContentDimensions(0, math.max(0, width - viewportWidth));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child != null && child.geometry!.visible) context.paintChild(child, offset.translate(-_pan, 0));
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) => transform.translateByDouble(-_pan, 0, 0, 1);

  @override
  double childCrossAxisPosition(RenderSliver child) => -_pan;

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    final child = this.child;
    if (child == null || child.geometry!.hitTestExtent <= 0) return false;
    final pan = _pan;
    return result.addWithAxisOffset(
      paintOffset: Offset(-pan, 0),
      mainAxisOffset: 0,
      crossAxisOffset: -pan,
      mainAxisPosition: mainAxisPosition,
      crossAxisPosition: crossAxisPosition,
      hitTest: child.hitTest,
    );
  }
}
