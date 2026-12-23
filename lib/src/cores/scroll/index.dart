library;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderViewport, ScrollCacheExtent, SliverPaintOrder, ViewportOffset;

import '../../components/index.dart' show ElComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart' show ElView, ElEvent;
import 'internal/viewport.dart' show BoxScrollViewport, ElShrinkWrappingViewport, ElViewport;
import 'position.dart' show ScrollHostController, ScrollHostPhysics, ScrollHostPointers, ElScrollHostPosition;
import 'refresh/index.dart' show ElRefreshController, ScrollRefresh, SliverRefresh;
import 'refresh/refresher.dart' show ElRefresher;

export 'nested/chain.dart' show ElNestedScrollParent;
export 'nested/delta_source.dart' show ElScrollDeltaSource;
export 'nested/scroll.dart' show ElNestedScroll;
export 'position.dart' show ElScrollHostPosition;
export 'refresh/index.dart' show ElRefreshController;
export 'refresh/refresher.dart' show ElRefreshIndicatorStatus, ElRefreshSnapshot, ElRefresher;
export 'sliver/grid.dart' show ElSliverGrid;
export 'sliver/list.dart' show ElSliverList, ElSliverRecyclerController;
export 'sliver/masonry.dart' show ElSliverMasonry;

/// 基于官方 [Scrollable] 的滚动容器。
///
/// 默认构造直接接收 children，全部挂载并按自然尺寸排列，只绘制可见部分；
/// [ElScroll.sliver] 接收 Sliver，用于回收列表、固定头部等组合。
///
/// 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边，
/// 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层，
/// 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。
/// 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。
/// 需要折叠头这类先于正文消费位移的效果时，用 ElNestedScroll 包住本组件。
/// 两种构造都可通过 [onRefresh] 开启下拉刷新。
class ElScroll extends StatefulWidget {
  /// 全量排列 [children]，各轴有界时撑满，无界时按内容收缩。
  /// 每项隔离重绘并带语义索引，滚动时只绘制与视口相交的子项。
  const ElScroll({
    super.key,
    required List<Widget> this.children,
    this.controller,
    this.onRefresh,
    this.refresher,
    this.refreshController,
    this.physics,
    this.scrollDirection = .vertical,
    this.reverse = false,
    this.padding = .zero,
    this.spacing = 0,
    this.clipBehavior = .hardEdge,
    this.primary,
    this.scrollBehavior,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.semanticChildCount,
    this.hitTestBehavior = .opaque,
    this.viewportDecorator,
  }) : slivers = null,
       center = null,
       anchor = 0,
       paintOrder = .firstIsTop,
       shrinkWrap = false,
       scrollCacheExtent = null,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(controller == null || primary != true),
       assert(semanticChildCount == null || semanticChildCount >= 0),
       assert(spacing >= 0 && spacing < double.infinity);

  /// 创建承载 [slivers] 的滚动容器，内边距与间距由各 Sliver 自己声明。
  const ElScroll.sliver({
    super.key,
    required List<Widget> this.slivers,
    this.center,
    this.controller,
    this.onRefresh,
    this.refresher,
    this.refreshController,
    this.physics,
    this.scrollDirection = .vertical,
    this.reverse = false,
    this.shrinkWrap = false,
    this.scrollCacheExtent = const ScrollCacheExtent.pixels(250),
    this.clipBehavior = .hardEdge,
    this.primary,
    this.scrollBehavior,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.semanticChildCount,
    this.hitTestBehavior = .opaque,
    this.anchor = 0,
    this.paintOrder = .firstIsTop,
    this.viewportDecorator,
  }) : children = null,
       padding = .zero,
       spacing = 0,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(controller == null || primary != true),
       assert(!shrinkWrap || center == null),
       assert(anchor >= 0 && anchor <= 1),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 按顺序排列的普通子项，在交叉轴上撑满视口；状态常驻，适合数量有限的内容。
  final List<Widget>? children;

  /// 按滚动顺序排列的 Sliver。
  final List<Widget>? slivers;

  /// 观察与驱动滚动位置的控制器。
  ///
  /// 外部控制器经内部适配器共享同一个真实位置，保留初始偏移、滚动命令及位置保存配置。
  final ScrollController? controller;

  /// 下拉刷新回调。为 null 时不启用刷新，返回的 Future 完成后收起指示器。
  final Future<void> Function()? onRefresh;

  /// 开启刷新时使用的指示器。省略时由组件预设提供。
  final ElRefresher? refresher;

  /// 用于程序化触发刷新或收起刷新指示器。
  final ElRefreshController? refreshController;

  /// 滚动物理，默认读取环境 [ScrollConfiguration]。
  final ScrollPhysics? physics;

  /// 滚动主轴。
  final Axis scrollDirection;

  /// 是否反转滚动方向。
  final bool reverse;

  /// [children] 四周的内边距。
  final EdgeInsetsGeometry padding;

  /// 相邻 [children] 之间的主轴间距。
  final double spacing;

  /// 仅 [ElScroll.sliver] 使用，是否按内容尺寸收缩主轴。
  final bool shrinkWrap;

  /// 仅 [ElScroll.sliver] 使用，视口前后预先布局的范围，默认各 250 逻辑像素。
  final ScrollCacheExtent? scrollCacheExtent;

  /// 视口裁剪行为。
  final Clip clipBehavior;

  /// 是否继承 PrimaryScrollController，缺省遵循官方平台与方向规则。
  /// 默认内容溢出时才滚动；显式设为 true 且未指定 physics 时，短列表也接受拖动。
  final bool? primary;

  /// 当前滚动容器的输入设备、物理与越界表现配置。
  final ScrollBehavior? scrollBehavior;

  /// 拖动起点的取值方式。
  final DragStartBehavior dragStartBehavior;

  /// 拖动时是否收起软键盘，缺省读取滚动配置。
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// 用于恢复滚动位置的标识。
  final String? restorationId;

  /// 参与滚动语义的业务子项数量。
  final int? semanticChildCount;

  /// 空白区域的命中行为。
  final HitTestBehavior hitTestBehavior;

  /// 仅 [ElScroll.sliver] 使用，零滚动偏移在视口主轴上的相对位置。
  final double anchor;

  /// 仅 [ElScroll.sliver] 使用，控制 Sliver 之间的绘制与命中顺序。
  final SliverPaintOrder paintOrder;

  /// 零滚动偏移对应的 Sliver Key，仅 sliver 构造提供。
  final Key? center;

  /// 在滚动宿主内包装实际视口，供固定装饰或自定义视口尺寸布局使用。
  ///
  /// 接收到的约束已扣除平台滚动条占位；返回组件应给 viewport 有界约束。
  /// 包装内容与正文共用滚轮路由，滚动条仍围绕整个返回组件布局。
  /// 包装内容自动接入滚动语义；固定装饰可用 [Semantics] 的 tagForChildren
  /// 添加 [RenderViewport.excludeFromScrolling]，使其独立于正文滚动语义区域。
  /// 这一标记层保持默认的 `container: false`，由装饰内部声明按钮等语义边界。
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  @override
  State<ElScroll> createState() => _ElScrollState();

  Widget _buildScrollView(BuildContext context, ScrollHostController activeController, ScrollHostPointers pointers) {
    final effectivePrimary =
        primary ?? (controller == null && PrimaryScrollController.shouldInherit(context, scrollDirection));
    final userController = effectivePrimary ? PrimaryScrollController.maybeOf(context) : controller;
    activeController.bind(userController);

    Widget scrollable = _HostScrollView(
      scroll: this,
      controller: activeController,
      physics: ScrollHostPhysics(parent: physics ?? (primary == true ? const AlwaysScrollableScrollPhysics() : null)),
    );
    if (effectivePrimary && userController != null) scrollable = PrimaryScrollController.none(child: scrollable);
    return ElView(
      event: ElEvent(
        onPointerDown: (event) => pointers.down(event.pointer, event.globalPosition, activeController),
        onPointerUp: (event) => pointers.up(event.pointer, activeController),
        onPointerCancel: (event) => pointers.cancel(event.pointer, activeController),
        onPointerPanZoomStart: (event) => pointers.down(event.pointer, event.globalPosition, activeController),
        onPointerPanZoomEnd: (event) => pointers.up(event.pointer, activeController),
        behavior: .deferToChild,
      ),
      child: scrollable,
    );
  }
}

class _ElScrollState extends State<ElScroll> {
  final _host = ScrollHostController();
  final _pointers = ScrollHostPointers();

  @override
  Widget build(BuildContext context) => widget._buildScrollView(context, _host, _pointers);

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }
}

// 让官方 ScrollView 负责键盘、恢复、语义和滚动配置，只替换视口与位置接入。
class _HostScrollView extends ScrollView {
  _HostScrollView({required this.scroll, required super.controller, required super.physics})
    : super(
        primary: false,
        scrollDirection: scroll.scrollDirection,
        reverse: scroll.reverse,
        shrinkWrap: scroll.shrinkWrap,
        scrollCacheExtent: scroll.scrollCacheExtent,
        clipBehavior: scroll.clipBehavior,
        scrollBehavior: scroll.scrollBehavior,
        dragStartBehavior: scroll.dragStartBehavior,
        keyboardDismissBehavior: scroll.keyboardDismissBehavior,
        restorationId: scroll.restorationId,
        semanticChildCount: scroll.semanticChildCount ?? scroll.children?.length,
        hitTestBehavior: scroll.hitTestBehavior,
        anchor: scroll.anchor,
        center: scroll.center,
        paintOrder: scroll.paintOrder,
      );

  final ElScroll scroll;

  ScrollRefresh? get _refresh {
    final onRefresh = scroll.onRefresh;
    if (onRefresh == null) return null;
    return ScrollRefresh(
      onRefresh: onRefresh,
      controller: scroll.refreshController,
      refresherBuilder: (context) =>
          scroll.refresher ??
          ElComponentProvider.of(context).refresherBuilder?.call(context) ??
          (throw FlutterError('请为开启下拉刷新的 ElScroll 指定 refresher，或在 ElComponents 中提供 refresherBuilder。')),
    );
  }

  @override
  List<Widget> buildSlivers(BuildContext context) {
    final slivers = scroll.slivers;
    if (slivers == null) return const [];
    final refresh = _refresh;
    return refresh == null ? slivers : [SliverRefresh(child: refresh), ...slivers];
  }

  @override
  Widget buildViewport(BuildContext context, ViewportOffset offset, AxisDirection axisDirection, List<Widget> slivers) {
    final position = offset as ElScrollHostPosition;
    final devices = (scrollBehavior ?? ScrollConfiguration.of(context)).dragDevices;
    final Widget viewport;
    if (scroll.children case final children?) {
      viewport = BoxScrollViewport(
        axisDirection: axisDirection,
        offset: offset,
        padding: scroll.padding.resolve(Directionality.maybeOf(context)),
        spacing: scroll.spacing,
        clipBehavior: clipBehavior,
        dragDevices: devices,
        hitTestBehavior: hitTestBehavior,
        refresh: _refresh,
        children: children,
      );
    } else if (shrinkWrap) {
      viewport = ElShrinkWrappingViewport(
        axisDirection: axisDirection,
        offset: offset,
        slivers: slivers,
        scrollCacheExtent: scrollCacheExtent,
        clipBehavior: clipBehavior,
        paintOrder: paintOrder,
        dragDevices: devices,
        hitTestBehavior: hitTestBehavior,
      );
    } else {
      viewport = ElViewport(
        axisDirection: axisDirection,
        offset: offset,
        slivers: slivers,
        scrollCacheExtent: scrollCacheExtent,
        clipBehavior: clipBehavior,
        center: center,
        anchor: anchor,
        paintOrder: paintOrder,
        dragDevices: devices,
        hitTestBehavior: hitTestBehavior,
      );
    }
    final decorator = scroll.viewportDecorator;
    final decorated = decorator == null
        ? viewport
        : Semantics(tagForChildren: RenderViewport.useTwoPaneSemantics, child: decorator(context, viewport));
    final content = ElView(
      event: ElEvent(
        behavior: hitTestBehavior,
        onPointerSignal: (e) => position.handlePointerSignal(e.pointerEvent as PointerSignalEvent),
      ),
      child: decorated,
    );
    return content;
  }
}
