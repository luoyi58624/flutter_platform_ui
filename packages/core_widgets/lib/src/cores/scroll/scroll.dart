import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart' as flutter show Semantics;

import '../../../flutter_widgets.dart';
import '../component/index.dart';
import '../../events/event.dart' show Event;
import '../div/index.dart' show Div;
import 'nested/chain.dart' show NestedScrollParent;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'position.dart' show ScrollHostController, ScrollHostPhysics, ScrollHostPointers, ScrollHostPosition;
import 'refresh/refresher.dart';
import 'scrollbar/scrollbar.dart';
import 'viewport.dart'
    show
        MultiScrollViewport,
        ElShrinkWrappingViewport,
        ElViewport,
        RefreshViewport,
        RenderBoxRefresh,
        SingleScrollViewport;

part 'refresh/internal.dart';

/// 基于官方 [Scrollable] 的滚动容器。
///
/// 默认构造对所有 [children] 进行布局，只绘制与可视窗口相交的子项；
/// [Scroll.single] 按单个子节点的尺寸收缩，适合表单和有最大尺寸限制的弹窗；
/// [Scroll.sliver] 接收 Sliver，用于回收列表、固定头部等组合。
///
/// 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边，
/// 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层，
/// 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。
/// 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。
/// 需要折叠头这类先于正文消费位移的效果时，用 NestedScroll 包住本组件。
/// 三种构造都支持 [scrollbar] 和 [refresher]，未指定时读取 [ComponentProvider]。
class Scroll extends StatefulWidget {
  /// 对所有子项进行布局，只绘制与可视窗口相交的子项。
  ///
  /// 各轴有界时撑满，无界时按内容收缩。每个子项都有独立的重绘边界和语义索引。
  /// 仅滚动偏移变化时，复用已有布局结果。
  const Scroll({
    super.key,
    required List<Widget> this.children,
    this.controller,
    this.scrollbar,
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
  }) : child = null,
       slivers = null,
       center = null,
       anchor = 0,
       paintOrder = .firstIsTop,
       shrinkWrap = false,
       scrollCacheExtent = null,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(controller == null || primary != true),
       assert(semanticChildCount == null || semanticChildCount >= 0),
       assert(spacing >= 0 && spacing < double.infinity);

  /// 让单个 [child] 沿主轴自由布局，交叉轴保留父级约束。
  ///
  /// 视口在父约束内按内容（含 [padding]）收缩，超出可用空间时滚动。
  /// 正文始终完整挂载，长列表建议使用 [Scroll.sliver]。
  const Scroll.single({
    super.key,
    this.child,
    this.controller,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.refreshController,
    this.physics,
    this.scrollDirection = .vertical,
    this.reverse = false,
    EdgeInsetsGeometry? padding,
    this.clipBehavior = .hardEdge,
    this.primary,
    this.scrollBehavior,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.hitTestBehavior = .opaque,
    this.viewportDecorator,
  }) : children = null,
       slivers = null,
       padding = padding ?? EdgeInsets.zero,
       spacing = 0,
       semanticChildCount = null,
       center = null,
       anchor = 0,
       paintOrder = .firstIsTop,
       shrinkWrap = false,
       scrollCacheExtent = null,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(controller == null || primary != true);

  /// 创建承载 [slivers] 的滚动容器，内边距与间距由各 Sliver 自己声明。
  const Scroll.sliver({
    super.key,
    required List<Widget> this.slivers,
    this.center,
    this.controller,
    this.scrollbar,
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
  }) : child = null,
       children = null,
       padding = .zero,
       spacing = 0,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(controller == null || primary != true),
       assert(!shrinkWrap || center == null),
       assert(anchor >= 0 && anchor <= 1),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// [Scroll.single] 的单个正文节点；为空时视口取父约束允许的最小尺寸。
  final Widget? child;

  /// 按顺序排列的普通子项，在交叉轴上撑满视口；状态常驻，适合数量有限的内容。
  final List<Widget>? children;

  /// 按滚动顺序排列的 Sliver。
  final List<Widget>? slivers;

  /// 观察与驱动滚动位置的控制器。
  ///
  /// 外部控制器经内部适配器共享同一个真实位置，保留初始偏移、滚动命令及位置保存配置。
  final ScrollController? controller;

  /// 当前列表的滚动条。默认按平台选择，可通过 [ComponentProvider] 替换或用 [NoScrollbar] 关闭。
  final Scrollbar? scrollbar;

  /// 下拉刷新回调。为 null 时不启用刷新，返回的 Future 完成后收起指示器。
  final Future<void> Function()? onRefresh;

  /// 传入 [onRefresh] 后默认使用平台刷新器。显式指定的刷新器优先于组件预设。
  final Refresher? refresher;

  /// 用于程序化触发刷新或收起刷新指示器。
  final RefreshController? refreshController;

  /// 滚动物理，默认读取环境 [ScrollConfiguration]。
  final ScrollPhysics? physics;

  /// 滚动主轴。
  final Axis scrollDirection;

  /// 是否反转滚动方向。
  final bool reverse;

  /// [child] 或 [children] 四周的内边距，随内容滚动。
  final EdgeInsetsGeometry padding;

  /// 相邻 [children] 之间的主轴间距。
  final double spacing;

  /// 仅 [Scroll.sliver] 使用，是否按内容尺寸收缩主轴。
  final bool shrinkWrap;

  /// 仅 [Scroll.sliver] 使用，视口前后预先布局的范围，默认各 250 逻辑像素。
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

  /// 仅 [Scroll.sliver] 使用，零滚动偏移在视口主轴上的相对位置。
  final double anchor;

  /// 仅 [Scroll.sliver] 使用，控制 Sliver 之间的绘制与命中顺序。
  final SliverPaintOrder paintOrder;

  /// 零滚动偏移对应的 Sliver Key，仅 sliver 构造提供。
  final Key? center;

  /// 在滚动宿主内包装实际视口，供固定装饰或自定义视口尺寸布局使用。
  ///
  /// 接收到的约束已扣除平台滚动条占位；返回组件应给 viewport 有界约束。
  /// 包装内容与正文共用滚轮路由，滚动条仍围绕整个返回组件布局。
  /// 包装内容自动接入滚动语义；固定装饰可用 Flutter 原生 Semantics 的 tagForChildren
  /// 添加 [RenderViewport.excludeFromScrolling]，使其独立于正文滚动语义区域。
  /// 这一标记层保持默认的 `container: false`，由装饰内部声明按钮等语义边界。
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  @override
  State<Scroll> createState() => _ScrollState();

  Widget _buildScrollView(
    BuildContext context,
    ScrollHostController activeController,
    ScrollHostPointers pointers,
    Key viewKey,
  ) {
    final effectivePrimary =
        primary ?? (controller == null && PrimaryScrollController.shouldInherit(context, scrollDirection));
    final userController = effectivePrimary ? PrimaryScrollController.maybeOf(context) : controller;
    activeController.bind(userController);

    final behavior = scrollBehavior ?? ScrollConfiguration.of(context);
    final bar = scrollbar ?? ComponentProvider.of(context).scrollbarBuilder?.call(context);
    Widget scrollable = _HostScrollView(
      key: viewKey,
      scroll: this,
      controller: activeController,
      // 只关本层自动安装的滚动条，不改变嵌套列表的配置。
      scrollBehavior: behavior.copyWith(scrollbars: false),
      refresherBuilder: onRefresh != null && refresher == null ? ComponentProvider.of(context).refresherBuilder : null,
      physics: ScrollHostPhysics(parent: physics ?? (primary == true ? const AlwaysScrollableScrollPhysics() : null)),
    );
    if (bar != null) {
      scrollable = bar.build(
        context,
        scrollable,
        ScrollableDetails(
          direction: getAxisDirectionFromAxisReverseAndDirectionality(context, scrollDirection, reverse),
          controller: activeController,
          decorationClipBehavior: clipBehavior,
        ),
      );
    }
    if (effectivePrimary && userController != null) {
      scrollable = PrimaryScrollController.none(child: scrollable);
    }
    return Div(
      event: Event(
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

class _ScrollState extends State<Scroll> {
  final _host = ScrollHostController();
  final _pointers = ScrollHostPointers();
  // 切换预设时滚动条可能增减包装层，保留正文、位置与刷新会话。
  final _viewKey = GlobalKey();

  @override
  Widget build(BuildContext context) => widget._buildScrollView(context, _host, _pointers, _viewKey);

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }
}

// 让官方 ScrollView 负责键盘、恢复、语义和滚动配置，只替换视口与位置接入。
class _HostScrollView extends ScrollView {
  _HostScrollView({
    required super.key,
    required this.scroll,
    required this.refresherBuilder,
    required super.controller,
    required super.physics,
    required super.scrollBehavior,
  }) : super(
         primary: false,
         scrollDirection: scroll.scrollDirection,
         reverse: scroll.reverse,
         shrinkWrap: scroll.shrinkWrap,
         scrollCacheExtent: scroll.scrollCacheExtent,
         clipBehavior: scroll.clipBehavior,
         dragStartBehavior: scroll.dragStartBehavior,
         keyboardDismissBehavior: scroll.keyboardDismissBehavior,
         restorationId: scroll.restorationId,
         semanticChildCount: scroll.semanticChildCount ?? scroll.children?.length,
         hitTestBehavior: scroll.hitTestBehavior,
         anchor: scroll.anchor,
         center: scroll.center,
         paintOrder: scroll.paintOrder,
       );

  final Scroll scroll;
  final RefresherBuilder? refresherBuilder;

  _ScrollRefresh? get _refresh {
    final onRefresh = scroll.onRefresh;
    final explicit = scroll.refresher;
    final builder = refresherBuilder;
    if (onRefresh == null || (explicit == null && builder == null)) return null;
    return _ScrollRefresh(
      onRefresh: onRefresh,
      controller: scroll.refreshController,
      refresherBuilder: explicit == null ? builder! : (_) => explicit,
    );
  }

  @override
  List<Widget> buildSlivers(BuildContext context) {
    final slivers = scroll.slivers;
    if (slivers == null) return const [];
    final refresh = _refresh;
    return refresh == null ? slivers : [_SliverRefresh(child: refresh), ...slivers];
  }

  @override
  Widget buildViewport(BuildContext context, ViewportOffset offset, AxisDirection axisDirection, List<Widget> slivers) {
    final position = offset as ScrollHostPosition;
    final devices = (scrollBehavior ?? ScrollConfiguration.of(context)).dragDevices;
    final Widget viewport;
    if (scroll.children case final children?) {
      viewport = MultiScrollViewport(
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
    } else if (scroll.slivers == null) {
      final child = scroll.child;
      viewport = SingleScrollViewport(
        axisDirection: axisDirection,
        offset: offset,
        clipBehavior: clipBehavior,
        dragDevices: devices,
        hitTestBehavior: hitTestBehavior,
        refresh: _refresh,
        child: child == null || scroll.padding == EdgeInsets.zero
            ? child
            : Padding(padding: scroll.padding, child: child),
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
        : flutter.Semantics(tagForChildren: RenderViewport.useTwoPaneSemantics, child: decorator(context, viewport));
    final content = Div(
      event: Event(
        behavior: hitTestBehavior,
        onPointerSignal: (e) => position.handlePointerSignal(e.pointerEvent as PointerSignalEvent),
      ),
      child: decorated,
    );
    return content;
  }
}

/// 程序化控制一个已挂载的刷新器。
class RefreshController {
  /// 创建可绑定到一个刷新器的控制器。
  RefreshController();

  _RefreshMotion? _motion;

  /// 触发刷新并等待本次任务结束，不等待完成提示和收起动画。
  ///
  /// 刷新中重复调用返回同一 Future，回调异常原样传递给调用方。
  /// 未挂载或当前无法触发时立即完成。[close] 不会取消已发出的请求。
  Future<void> show() => _motion?.show() ?? Future<void>.value();

  /// 提前收起指示器，已开始的请求继续由调用方管理。
  void close() => _motion?.close();

  void _attach(_RefreshMotion motion) {
    assert(_motion == null || identical(_motion, motion), '一个 RefreshController 只能绑定一个刷新器');
    _motion = motion;
  }

  void _detach(_RefreshMotion motion) {
    if (identical(_motion, motion)) _motion = null;
  }
}
