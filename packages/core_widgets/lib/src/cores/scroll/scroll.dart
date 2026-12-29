import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show HapticFeedback;

import '../../../flutter_widgets.dart';
import '../component/index.dart';
import 'nested/chain.dart' show NestedScrollParent;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'physics/physics.dart';
import 'position.dart';
import 'scrollbar/scrollbar.dart';
import 'viewport.dart';

part 'state.dart';
part 'refresh/refresher.dart';
part 'refresh/internal.dart';

/// 通过 EventEngin 驱动的滚动容器。
///
/// [child] 为 Widget 时沿主轴自然收缩，适合表单、弹窗；为 `List<Widget>` 时
/// 普通成员全部挂载，虚拟段按自身策略开窗。虚拟段需放入列表而非单独传入。
/// 用 `GlobalKey<ScrollState>` 从外部交互，或通过 [Scroll.of] 在正文中读取。
///
/// 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边，
/// 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层，
/// 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。
/// 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。
/// 需要折叠头这类先于正文消费位移的效果时，用 NestedScroll 包住本组件。
/// 支持 [scrollbar] 和 [refresher]，未指定时读取 [ComponentProvider]。
class Scroll extends StatefulWidget {
  /// 非订阅读取最近一层单轴滚动状态，没有祖先时返回 null。
  static ScrollState? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ScrollStateScope>()?.state;

  /// 非订阅读取最近一层单轴滚动状态。需要响应位移时单独监听 offsetListenable。
  static ScrollState of(BuildContext context) =>
      maybeOf(context) ?? (throw FlutterError('Scroll.of 找不到单轴 Scroll 祖先，请使用正文后代的 BuildContext：$context'));

  @override
  ScrollState createState() => ScrollState();

  /// 首次挂载且没有已恢复位置时的初始偏移。
  final double initialPixels;

  /// 停稳时是否用 PageStorage 保存像素位置。
  final bool keepOffset;

  /// 创建单轴滚动。普通 Widget 忽略 spacing；空列表请显式写作 `<Widget>[]`。
  const Scroll({
    super.key,
    required this.child,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.physics,
    this.overscrollBuilder,
    this.adjust,
    this.pinToEnd = false,
    this.scrollDirection = .vertical,
    this.reverse = false,
    this.padding = .zero,
    this.spacing = 0,
    this.center,
    this.anchor = 0,
    this.paintOrder = .lastIsTop,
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
    this.viewportDecorator,
  }) : assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(!shrinkWrap || center == null),
       assert(anchor >= 0 && anchor <= 1),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 单个 Widget 或 `List<Widget>`。列表直接成员可混排普通盒、列表、网格和瀑布流。
  final Object child;

  /// 当前列表的滚动条。默认按平台选择，可通过 [ComponentProvider] 替换或用 [NoScrollbar] 关闭。
  final Scrollbar? scrollbar;

  /// 下拉刷新回调。为 null 时不启用刷新，返回的 Future 完成后收起指示器。
  final Future<void> Function()? onRefresh;

  /// 传入 [onRefresh] 后默认使用平台刷新器。可通过 [ScrollState.refresh] 主动刷新。
  /// 不传 [onRefresh] 时不绑定刷新器，也不读取刷新器预设。
  final Refresher? refresher;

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

  /// [child] 四周的内边距，随内容滚动。
  final EdgeInsetsGeometry padding;

  /// 仅分隔列表中相邻的直接成员，单个 Widget 忽略此值。
  final double spacing;

  /// 仅列表使用，是否按内容尺寸收缩主轴。
  final bool shrinkWrap;

  /// 仅列表使用，默认前后各预留 250 逻辑像素。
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

  /// 仅列表使用，零滚动偏移在视口主轴上的相对位置。
  final double anchor;

  /// 仅列表使用，控制区段之间的绘制与命中顺序。
  final VirtualPaintOrder paintOrder;

  /// 零滚动偏移对应的区段 Key，仅列表使用。
  final Key? center;

  /// 在滚动宿主内包装实际视口，供固定装饰或自定义视口尺寸布局使用。
  ///
  /// 接收到的约束已扣除平台滚动条占位；返回组件应给 viewport 有界约束。
  /// 包装内容与正文共用滚轮路由，滚动条仍围绕整个返回组件布局。
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  ScrollHost _configure(BuildContext context, ScrollState state) {
    final direction = getAxisDirectionFromAxisReverseAndDirectionality(context, scrollDirection, reverse);
    final components = ComponentProvider.of(context);
    final behavior = scrollBehavior ?? ScrollConfiguration.of(context);
    return ScrollHost(
      initialPixels: initialPixels,
      keepOffset: keepOffset,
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
      semanticChildCount: semanticChildCount,
      builder: (context, position, _, devices, key) {
        // 此处已在本层 ScrollScope 内，预设能读取当前列表而不是外层列表的位置。
        final bar = scrollbar ?? components.scrollbarBuilder(context);
        state._refresh = onRefresh == null ? null : refresher ?? components.refresherBuilder(context);
        final refresh = onRefresh == null
            ? null
            : _ScrollRefresh(position: position, refresher: state._refresh!, onRefresh: onRefresh!);
        final inset = padding.resolve(Directionality.maybeOf(context));
        final Widget body;
        final items = child;
        if (items is List<Widget>) {
          if (!spacing.isFinite || spacing < 0) {
            throw ArgumentError.value(spacing, 'spacing', '列表间距必须非负且有限');
          }
          body = VirtualViewport(
            axisDirection: direction,
            offset: position,
            clipBehavior: clipBehavior,
            dragDevices: devices,
            hitTestBehavior: hitTestBehavior,
            refresh: refresh,
            segments: items,
            padding: inset,
            spacing: spacing,
            center: center,
            anchor: anchor,
            paintOrder: paintOrder,
            shrinkWrap: shrinkWrap,
            scrollCacheExtent: scrollCacheExtent,
          );
        } else if (items is Widget) {
          body = SingleScrollViewport(
            axisDirection: direction,
            offset: position,
            clipBehavior: clipBehavior,
            dragDevices: devices,
            hitTestBehavior: hitTestBehavior,
            refresh: refresh,
            child: inset == .zero ? items : Padding(padding: inset, child: items),
          );
        } else {
          throw ArgumentError('Scroll.child 必须是 Widget 或 List<Widget>，实际为 ${items.runtimeType}');
        }
        final content = position.decorateOverscroll(
          overscrollBuilder ?? components.overscrollBuilder,
          KeyedSubtree(key: key, child: viewportDecorator?.call(context, body) ?? body),
        );
        return bar.build(context, content, position.driver, direction);
      },
    );
  }
}
