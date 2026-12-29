import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, precisionErrorTolerance, internal, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart'
    show SpringDescription, SpringSimulation, ScrollSpringSimulation, Simulation, FrictionSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/services.dart' show HapticFeedback, HardwareKeyboard;

import '../../../flutter_widgets.dart';
import '../component/index.dart';
import '../div/index.dart' show Div;
import '../../events/event.dart' show Event;
import '../div/event/engin.dart' show DragEventDetails, EventEngin, EventInput, PointerEventDetails, KeyEventDetails;
import 'nested/chain.dart' show NestedScrollParent, NestedScrollChain, NestedScrollNode;
import 'nested/scroll.dart' show nestedScrollNodeOf;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'physics/physics.dart';
import 'scrollbar/scrollbar.dart';
import 'viewport.dart';
import 'viewports/virtual/internal/render.dart' show RenderVirtualItems;

part 'internal/layout.dart';
part 'internal/movement.dart';
part 'internal/input.dart';
part 'internal/smooth_pointer_scroll.dart';
part 'internal/overscroll.dart';
part 'physics/motion.dart';
part 'internal/notifications.dart';
part 'state.dart';
part 'refresh/refresher.dart';
part 'refresh/internal.dart';

/// 通过 EventEngin 驱动的滚动容器。
///
/// 默认构造支持混排，[Scroll.single] 使用普通单盒，[Scroll.viewport] 使用自定义布局。
/// [children] 中的普通项全部布局，短内容服从父约束自然收缩。
/// 虚拟段必须有有限的主轴视口，列表、网格和瀑布流可以直接与普通项混排。
/// 用 `GlobalKey<ScrollState>` 从外部交互，或通过 [Scroll.of] 在正文中读取。
///
/// 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边，
/// 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层，
/// 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。
/// 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。
/// 需要折叠头这类先于正文消费位移的效果时，用 NestedScroll 包住本组件。
/// 支持 [scrollbar] 和 [refresher]，未指定时读取 [ComponentProvider]。
class Scroll extends StatefulWidget {
  /// 非订阅读取最近一层滚动状态，没有祖先时返回 null。
  static ScrollState? maybeOf(BuildContext context, {Axis? axis}) {
    var state = context.findAncestorStateOfType<ScrollState>();
    while (state != null && axis != null && state._enabled(axis) == null) {
      state = state.context.findAncestorStateOfType<ScrollState>();
    }
    return state;
  }

  /// 按内到外的顺序显露目标，每层重新读取目标坐标。
  static Future<void> reveal(
    BuildContext context, {
    double alignment = 0,
    Duration duration = .zero,
    Curve curve = Curves.ease,
  }) async {
    final target = context.findRenderObject();
    if (target == null) return;
    // 每层自己判断目标属于正文还是固定装饰。未提交行程的内层不能写入候选位置。
    var state = maybeOf(context);
    if (state == null && target.attached) target.showOnScreen(duration: duration, curve: curve);
    while (state != null && context.mounted && target.attached) {
      if (state.hasDimensions) {
        await state.ensureVisible(context, alignment: alignment, duration: duration, curve: curve);
      }
      if (!state.mounted) return;
      state = maybeOf(state.context);
    }
  }

  /// 非订阅读取最近一层滚动状态。需要响应位移时单独监听 offsetListenable。
  static ScrollState of(BuildContext context) =>
      maybeOf(context) ?? (throw FlutterError('Scroll.of 找不到Scroll 祖先，请使用正文后代的 BuildContext：$context'));

  @override
  ScrollState createState() => ScrollState();

  /// 首次挂载且没有已恢复位置时的初始偏移。
  final double initialPixels;

  /// 停稳时是否用 PageStorage 保存像素位置。
  final bool keepOffset;

  /// 创建一个由内容尺寸和父约束共同决定行程的滚动容器。
  const Scroll({
    super.key,
    required this.children,
    this.builder,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.physics,
    this.overscrollBuilder,
    this.pinToEnd = false,
    this.scrollAxis = .vertical,
    this.overflowX = false,
    this.overflowY = false,
    this.reverse = false,
    this.padding = .zero,
    this.spacing = 0,
    this.paintOrder = .lastIsTop,
    this.clipBehavior = .hardEdge,
    this.primary,
    this.scrollBehavior,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.semanticChildCount,
    this.hitTestBehavior = .opaque,
  }) : child = null,
       _viewportType = VirtualViewport,
       viewportBuilder = _virtualViewport,
       assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 单盒布局。只测量一个普通子项，不建立混排段目录。按需列表请使用默认构造。
  const Scroll.single({
    super.key,
    required Widget this.child,
    this.builder,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.physics,
    this.overscrollBuilder,
    this.pinToEnd = false,
    this.scrollAxis = .vertical,
    this.overflowX = false,
    this.overflowY = false,
    this.reverse = false,
    this.padding = .zero,
    this.clipBehavior = .hardEdge,
    this.primary,
    this.scrollBehavior,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.semanticChildCount,
    this.hitTestBehavior = .opaque,
  }) : _viewportType = SingleViewport,
       viewportBuilder = _singleViewport,
       children = const [],
       spacing = 0,
       paintOrder = .lastIsTop,
       assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 使用自己的渲染布局。视口通过 [ScrollState.applyDimensions] 提交范围，
  /// 自行根据实时偏移排列和绘制正文；滚动宿主不再替它平移内容。
  const Scroll.viewport({
    super.key,
    required this.viewportBuilder,
    this.builder,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.scrollbar,
    this.onRefresh,
    this.refresher,
    this.physics,
    this.overscrollBuilder,
    this.pinToEnd = false,
    this.scrollAxis = .vertical,
    this.overflowX = false,
    this.overflowY = false,
    this.reverse = false,
    this.clipBehavior = .hardEdge,
    this.primary,
    this.scrollBehavior,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.semanticChildCount,
    this.hitTestBehavior = .opaque,
  }) : child = null,
       _viewportType = CustomViewport,
       padding = .zero,
       children = const [],
       spacing = 0,
       paintOrder = .lastIsTop,
       assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 仅 [Scroll.single] 的普通正文。
  final Widget? child;

  /// 本层的视口构建器，不按滚动帧重新执行。默认构造和 [Scroll.single] 分别传入
  /// 混排与单盒视口，使用传入的本层 State 读取内容与配置；[Scroll.viewport] 接收
  /// 业务正文，由宿主提供尺寸提交边界。内置构建器不用于其他 Scroll 实例。
  final Widget Function(BuildContext context, ScrollState state) viewportBuilder;

  // 仅识别宿主边界。不能根据自定义闭包的身份变化判断换窗。
  final Type _viewportType;

  static Widget _virtualViewport(BuildContext context, ScrollState state) {
    final view = state.widget;
    final spacing = view.children.length > 1 ? view.spacing : 0.0;
    if (!spacing.isFinite || spacing < 0) {
      throw ArgumentError.value(spacing, 'spacing', '列表间距必须非负且有限');
    }
    return VirtualViewport(
      config: state._viewportConfig,
      refresh: state._indicator,
      segments: view.children,
      padding: view.padding.resolve(Directionality.maybeOf(context)),
      spacing: spacing,
      paintOrder: view.paintOrder,
    );
  }

  static Widget _singleViewport(BuildContext context, ScrollState state) => SingleViewport(
    config: state._viewportConfig,
    refresh: state._indicator,
    padding: state.widget.padding.resolve(Directionality.maybeOf(context)),
    child: state.widget.child!,
  );

  /// 默认构造按主轴排列的普通项和虚拟段。其他构造为空列表。
  final List<Widget> children;

  /// 当前列表的滚动条。默认按平台选择，可通过 [ComponentProvider] 替换或用 [NoScrollbar] 关闭。
  final Scrollbar? scrollbar;

  /// 下拉刷新回调。为 null 时不启用刷新，返回的 Future 完成后收起指示器。
  final Future<void> Function()? onRefresh;

  /// 可共享的刷新外观配置，默认使用平台预设。操作本视口请用 [ScrollState.showRefresh] 或 [ScrollState.closeRefresh]。
  /// 不传 [onRefresh] 时不绑定刷新器，也不读取刷新器预设。
  final Refresher? refresher;

  /// 覆盖 Components.scrollPhysics。默认 Android、Fuchsia 触边拉伸，其他平台回弹，macOS 减速更快。
  final ScrollPhysics? physics;

  /// 覆盖 Components.overscrollBuilder 的硬边界效果，默认使用 Flutter 的 StretchEffect。
  final Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  overscrollBuilder;

  /// 当前已在尾部时，追加内容后继续跟随尾部。
  final bool pinToEnd;

  /// 内容主轴和正文拖动方向。null 按纵向排版，允许手指同时平移两个方向。
  final Axis? scrollAxis;

  /// 纵向排列时放开普通子项的宽度上限。横向行程由实际宽度决定，不改变拖动方向。
  final bool overflowX;

  /// 横向排列时放开普通子项的高度上限。放开约束的子项必须自行给出有限尺寸。
  final bool overflowY;

  /// 是否反转内容主轴的排列与滚动方向。
  final bool reverse;

  /// 整组内容的内边距，随内容一起滚动，默认无留白。
  ///
  /// 首尾留白计入行程，不缩小视口或裁剪区域。交叉轴两侧留白从子项的
  /// 可用尺寸中扣除。只需给某一虚拟段留白时，可设置该段自身的 padding。
  final EdgeInsetsGeometry padding;

  /// 仅分隔相邻的直接成员；单项没有间距。
  final double spacing;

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

  /// 控制区段之间的绘制与命中顺序。
  final VirtualPaintOrder paintOrder;

  /// 在滚动条内、实际视口外组合固定区域或装饰。此处可以调用 [Scroll.of]。
  /// 包装会影响视口收到的约束；随内容移动的内边距请直接使用 [padding]。
  final Widget Function(BuildContext context, Widget viewport)? builder;
}
