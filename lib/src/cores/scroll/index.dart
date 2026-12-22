import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderViewport, ScrollCacheExtent, SliverPaintOrder, ViewportOffset;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../../components/index.dart' show ElComponentProvider;
import 'refresh/index.dart' show ElRefreshController, SliverRefresh;
import 'refresh/refresher.dart' show ElRefresher;
import 'list.dart' show ElSliverList;
import 'position.dart' show ScrollHostController, ScrollHostPhysics, ScrollHostPointers, ElScrollHostPosition;
import 'internal/viewport.dart' show ElShrinkWrappingViewport, ElViewport;

/// 基于官方 [Scrollable] 与 [Viewport] 的滚动容器。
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
class ElScroll extends HookWidget {
  /// 创建直接排列 [children] 的滚动容器。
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
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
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
  }) : slivers = null,
       center = null,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(controller == null || primary != true),
       assert(anchor >= 0 && anchor <= 1),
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
       addRepaintBoundaries = true,
       addSemanticIndexes = true,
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

  /// 自定义刷新器，省略时使用当前预设的刷新器，未安装预设时使用内置刷新器。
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

  /// 是否为每个 children 子项隔离重绘，默认 true；sliver 构造由各 Sliver 自己声明。
  final bool addRepaintBoundaries;

  /// 是否为 children 添加业务语义索引，默认 true；sliver 构造由各 Sliver 自己声明。
  final bool addSemanticIndexes;

  /// 是否按内容尺寸收缩主轴；适用于父布局在滚动方向没有给出有限尺寸的嵌套场景。
  final bool shrinkWrap;

  /// 视口前后预先布局的范围，默认各 250 逻辑像素；仅影响按需构建与复用的缓存窗口。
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

  /// 零滚动偏移在视口主轴上的相对位置。
  final double anchor;

  /// Sliver 之间的绘制与命中顺序。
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
  Widget build(BuildContext context) {
    final host = useMemoized(ScrollHostController.new);
    final pointers = useMemoized(ScrollHostPointers.new);
    final activeController = host;
    final effectivePrimary =
        primary ?? (controller == null && PrimaryScrollController.shouldInherit(context, scrollDirection));
    final userController = effectivePrimary ? PrimaryScrollController.maybeOf(context) : controller;
    useEffect(() {
      host.bind(userController);
      return host.dispose;
    }, const []);
    useValueChanged<ScrollController?, void>(userController, (_, _) {
      // useEffect(keys) 会在新 effect 挂载之后才 dispose 旧 effect，
      // 若旧清理执行 bind(null)，会把刚换上的 controller 再摘掉。
      host.bind(userController);
    });

    var slivers =
        this.slivers ??
        [
          SliverPadding(
            padding: padding,
            sliver: ElSliverList(
              spacing: spacing,
              stretch: true,
              addRepaintBoundaries: addRepaintBoundaries,
              addSemanticIndexes: addSemanticIndexes,
              children: children!,
            ),
          ),
        ];
    final onRefresh = this.onRefresh;
    if (onRefresh != null) {
      final refresher = this.refresher;
      slivers = [
        SliverRefresh(
          onRefresh: onRefresh,
          controller: refreshController,
          refresherBuilder: (context) => refresher ?? ElComponentProvider.of(context).refresherBuilder(context),
        ),
        ...slivers,
      ];
    }
    Widget scrollable = _HostScrollView(
      controller: activeController,
      physics: ScrollHostPhysics(parent: physics ?? (primary == true ? const AlwaysScrollableScrollPhysics() : null)),
      scrollDirection: scrollDirection,
      reverse: reverse,
      shrinkWrap: shrinkWrap,
      scrollCacheExtent: scrollCacheExtent,
      clipBehavior: clipBehavior,
      scrollBehavior: scrollBehavior,
      dragStartBehavior: dragStartBehavior,
      keyboardDismissBehavior: keyboardDismissBehavior,
      restorationId: restorationId,
      semanticChildCount: semanticChildCount ?? children?.length,
      hitTestBehavior: hitTestBehavior,
      anchor: anchor,
      center: center,
      paintOrder: paintOrder,
      slivers: slivers,
      viewportDecorator: viewportDecorator,
    );
    if (effectivePrimary && userController != null) scrollable = PrimaryScrollController.none(child: scrollable);
    return Listener(
      onPointerDown: (event) => pointers.down(event.pointer, event.position, activeController),
      onPointerUp: (event) => pointers.up(event.pointer, activeController),
      onPointerCancel: (event) => pointers.cancel(event.pointer, activeController),
      onPointerPanZoomStart: (event) => pointers.down(event.pointer, event.position, activeController),
      onPointerPanZoomEnd: (event) => pointers.up(event.pointer, activeController),
      child: scrollable,
    );
  }
}

// 让官方 ScrollView 负责键盘、恢复、语义和滚动配置，只替换视口与位置接入。
class _HostScrollView extends CustomScrollView {
  const _HostScrollView({
    required super.controller,
    required super.physics,
    required super.scrollDirection,
    required super.reverse,
    required super.shrinkWrap,
    required super.scrollCacheExtent,
    required super.clipBehavior,
    required super.scrollBehavior,
    required super.dragStartBehavior,
    required super.keyboardDismissBehavior,
    required super.restorationId,
    required super.semanticChildCount,
    required super.hitTestBehavior,
    required super.anchor,
    required super.center,
    required super.paintOrder,
    required super.slivers,
    required this.viewportDecorator,
  }) : super(primary: false);
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  @override
  Widget buildViewport(BuildContext context, ViewportOffset offset, AxisDirection axisDirection, List<Widget> slivers) {
    final position = offset as ElScrollHostPosition;
    final devices = (scrollBehavior ?? ScrollConfiguration.of(context)).dragDevices;
    final viewport = shrinkWrap
        ? ElShrinkWrappingViewport(
            axisDirection: axisDirection,
            offset: offset,
            slivers: slivers,
            scrollCacheExtent: scrollCacheExtent,
            clipBehavior: clipBehavior,
            paintOrder: paintOrder,
            dragDevices: devices,
            hitTestBehavior: hitTestBehavior,
          )
        : ElViewport(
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
    final decorator = viewportDecorator;
    final decorated = decorator == null
        ? viewport
        : Semantics(tagForChildren: RenderViewport.useTwoPaneSemantics, child: decorator(context, viewport));
    final content = Listener(
      behavior: hitTestBehavior,
      onPointerSignal: position.handlePointerSignal,
      child: decorated,
    );
    return content;
  }
}
