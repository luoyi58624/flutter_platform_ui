import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../../flutter_widgets.dart';
import '../component/index.dart';
import 'nested/chain.dart' show NestedScrollParent;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'physics/physics.dart';
import 'position.dart';
import 'refresh/refresher.dart';
import 'scrollbar/scrollbar.dart';
import 'viewport.dart';

part 'refresh/internal.dart';

/// 通过 EventEngin 驱动的滚动容器。
///
/// 默认构造对所有 [children] 进行布局，只绘制与可视窗口相交的子项；
/// [Scroll.single] 按单个子节点的尺寸收缩，适合表单和有最大尺寸限制的弹窗；
/// [Scroll.virtual] 可以混排普通组件和按需挂载的虚拟列表。
///
/// 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边，
/// 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层，
/// 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。
/// 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。
/// 需要折叠头这类先于正文消费位移的效果时，用 NestedScroll 包住本组件。
/// 三种构造都支持 [scrollbar] 和 [refresher]，未指定时读取 [ComponentProvider]。
class Scroll extends StatelessWidget {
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
    this.overscrollBuilder,
    this.adjust,
    this.pinToEnd = false,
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
       segments = null,
       center = null,
       anchor = 0,
       paintOrder = .firstIsTop,
       shrinkWrap = false,
       scrollCacheExtent = null,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0),
       assert(spacing >= 0 && spacing < double.infinity);

  /// 让单个 [child] 沿主轴自由布局，交叉轴保留父级约束。
  ///
  /// 视口在父约束内按内容（含 [padding]）收缩，超出可用空间时滚动。
  /// 正文始终完整挂载，长列表建议使用 [Scroll.virtual]。
  const Scroll.single({
    super.key,
    this.child,
    this.controller,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.refreshController,
    this.physics,
    this.overscrollBuilder,
    this.adjust,
    this.pinToEnd = false,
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
       segments = null,
       padding = padding ?? .zero,
       spacing = 0,
       semanticChildCount = null,
       center = null,
       anchor = 0,
       paintOrder = .firstIsTop,
       shrinkWrap = false,
       scrollCacheExtent = null,
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新');

  /// 创建承载 [segments] 的滚动容器，内边距与间距由各区段自己设置。
  const Scroll.virtual({
    super.key,
    required List<Widget> this.segments,
    this.center,
    this.controller,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.refreshController,
    this.physics,
    this.overscrollBuilder,
    this.adjust,
    this.pinToEnd = false,
    this.scrollDirection = .vertical,
    this.reverse = false,
    this.shrinkWrap = false,
    this.scrollCacheExtent = const .pixels(250),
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
       assert(!shrinkWrap || center == null),
       assert(anchor >= 0 && anchor <= 1),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// [Scroll.single] 的单个正文节点；为空时视口取父约束允许的最小尺寸。
  final Widget? child;

  /// 按顺序排列的普通子项，在交叉轴上撑满视口；状态常驻，适合数量有限的内容。
  final List<Widget>? children;

  /// 按滚动顺序排列的区段。
  final List<Widget>? segments;

  /// 观察与驱动滚动位置的控制器。
  ///
  /// 每个位置由独立控制器驱动；未传入时由宿主自行创建和释放。
  final ScrollDriver? controller;

  /// 当前列表的滚动条。默认按平台选择，可通过 [ComponentProvider] 替换或用 [NoScrollbar] 关闭。
  final Scrollbar? scrollbar;

  /// 下拉刷新回调。为 null 时不启用刷新，返回的 Future 完成后收起指示器。
  final Future<void> Function()? onRefresh;

  /// 传入 [onRefresh] 后默认使用平台刷新器。显式指定的刷新器优先于组件预设。
  final Refresher? refresher;

  /// 用于程序化触发刷新或收起刷新指示器。
  final RefreshController? refreshController;

  /// 覆盖 Components.scrollPhysics。默认 Android、Fuchsia 触边拉伸，其他平台回弹，macOS 减速更快。
  final ScrollPhysics? physics;

  /// 覆盖 Components.overscrollBuilder 的硬边界效果，默认使用 Flutter 的 StretchEffect。
  final OverscrollBuilder? overscrollBuilder;

  /// 尺寸变化时重新计算定位，例如使选项保持居中。返回目标像素值。
  final double Function(ScrollHostPosition position, double pixels)? adjust;

  /// 当前已在尾部时，追加内容后继续跟随尾部。
  final bool pinToEnd;

  /// 滚动主轴。
  final Axis scrollDirection;

  /// 是否反转滚动方向。
  final bool reverse;

  /// [child] 或 [children] 四周的内边距，随内容滚动。
  final EdgeInsetsGeometry padding;

  /// 相邻 [children] 之间的主轴间距。
  final double spacing;

  /// 仅 [Scroll.virtual] 使用，是否按内容尺寸收缩主轴。
  final bool shrinkWrap;

  /// 仅 [Scroll.virtual] 使用，默认前后各预留 250 逻辑像素。
  /// 连续滑动中，列表和网格在同一预算内按行移动缓存窗口；设为零则不预取。
  final ScrollCacheExtent? scrollCacheExtent;

  /// 视口裁剪行为。
  final Clip clipBehavior;

  /// 设为 true 时允许用方向键、Page Up/Down、Home/End 滚动。
  /// 主滚动区即使不足一屏也接受拖动，仍保留平台的边界行为。禁用用户滚动时除外。
  final bool? primary;

  /// 读取拖动设备、滚轮换轴键和目标平台；不安装平台手势识别器。
  final ScrollBehavior? scrollBehavior;

  /// 拖动起点的取值方式。
  final DragStartBehavior dragStartBehavior;

  /// 设为 onDrag 时在起拖后收起软键盘；默认不主动收起。
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// 用于恢复滚动位置的标识。
  final String? restorationId;

  /// 参与滚动语义的业务子项数量。
  final int? semanticChildCount;

  /// 空白区域的命中行为。
  final HitTestBehavior hitTestBehavior;

  /// 仅 [Scroll.virtual] 使用，零滚动偏移在视口主轴上的相对位置。
  final double anchor;

  /// 仅 [Scroll.virtual] 使用，控制区段之间的绘制与命中顺序。
  final VirtualPaintOrder paintOrder;

  /// 零滚动偏移对应的区段 Key，仅 virtual 构造提供。
  final Key? center;

  /// 在滚动宿主内包装实际视口，供固定装饰或自定义视口尺寸布局使用。
  ///
  /// 接收到的约束已扣除平台滚动条占位；返回组件应给 viewport 有界约束。
  /// 包装内容与正文共用滚轮路由，滚动条仍围绕整个返回组件布局。
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  @override
  Widget build(BuildContext context) {
    final direction = getAxisDirectionFromAxisReverseAndDirectionality(context, scrollDirection, reverse);
    final components = ComponentProvider.of(context);
    final bar = scrollbar ?? components.scrollbarBuilder?.call(context);
    final behavior = scrollBehavior ?? ScrollConfiguration.of(context);
    return ScrollHost(
      driver: controller,
      direction: direction,
      behavior: behavior,
      keyboard: primary == true,
      physics: physics ?? components.scrollPhysics(behavior.getPlatform(context)),
      dragStart: dragStartBehavior,
      hitTest: hitTestBehavior,
      dismiss: keyboardDismissBehavior,
      adjust: adjust,
      pinToEnd: pinToEnd,
      restorationId: restorationId,
      semanticChildCount: semanticChildCount ?? children?.length,
      builder: (context, position, _, devices, key) {
        final explicit = refresher;
        final builder = onRefresh == null || explicit != null ? null : components.refresherBuilder;
        final refresh = onRefresh == null || (explicit == null && builder == null)
            ? null
            : _ScrollRefresh(
                onRefresh: onRefresh!,
                controller: refreshController,
                refresherBuilder: explicit == null ? builder! : (_) => explicit,
              );
        final inset = padding.resolve(Directionality.maybeOf(context));
        final Widget body;
        if (children case final items?) {
          body = MultiScrollViewport(
            axisDirection: direction,
            offset: position,
            clipBehavior: clipBehavior,
            dragDevices: devices,
            hitTestBehavior: hitTestBehavior,
            refresh: refresh,
            padding: inset,
            spacing: spacing,
            children: items,
          );
        } else if (segments case final items?) {
          body = VirtualViewport(
            axisDirection: direction,
            offset: position,
            clipBehavior: clipBehavior,
            dragDevices: devices,
            hitTestBehavior: hitTestBehavior,
            refresh: refresh,
            segments: items,
            center: center,
            anchor: anchor,
            paintOrder: paintOrder,
            shrinkWrap: shrinkWrap,
            scrollCacheExtent: scrollCacheExtent,
          );
        } else {
          body = SingleScrollViewport(
            axisDirection: direction,
            offset: position,
            clipBehavior: clipBehavior,
            dragDevices: devices,
            hitTestBehavior: hitTestBehavior,
            refresh: refresh,
            child: child == null || inset == .zero ? child : Padding(padding: inset, child: child),
          );
        }
        final content = position.decorateOverscroll(
          overscrollBuilder ?? components.overscrollBuilder,
          KeyedSubtree(key: key, child: viewportDecorator?.call(context, body) ?? body),
        );
        return bar?.build(context, content, position.driver, direction) ?? content;
      },
    );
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
