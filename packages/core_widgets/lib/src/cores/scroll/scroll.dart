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
import '../../components/app/index.dart';
import '../div/index.dart' show Div;
import '../../events/event.dart' show Event, EventConfig;
import '../div/event/engin.dart' show DragEventDetails, EventEngin, EventInput, PointerEventDetails, KeyEventDetails;
import 'nested/chain.dart' show NestedScrollParent, NestedScrollChain, NestedScrollNode;
import 'nested/scroll.dart' show nestedScrollNodeOf;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'physics/clamp.dart' show ClampScrollPhysics;
import 'physics/physics.dart';
import 'refresh/refresher.dart' show Refresher, RefreshIndicatorStatus, RefreshSnapshot;
import 'scrollbar/scrollbar.dart';
import 'viewport.dart';
import 'viewports/virtual/internal/render.dart' show RenderVirtualItems;

part 'internal/layout.dart';
part 'internal/movement.dart';
part 'internal/input.dart';
part 'internal/interaction.dart';
part 'internal/smooth_pointer_scroll.dart';
part 'internal/overscroll.dart';
part 'physics/motion.dart';
part 'internal/notifications.dart';
part 'state.dart';
part 'refresh/internal.dart';

/// 让超出窗口的内容可以滚动。
///
/// 多个控件或虚拟列表用 [Scroll]，一整块内容用 [Scroll.single]，自定义布局用 [Scroll.viewport]。
/// [children] 中的普通项全部布局，短内容服从父约束自然收缩。
/// 虚拟段必须有有限的主轴视口，列表、网格和瀑布流可以直接与普通项混排。
/// 用 `GlobalKey<ScrollState>` 从外部交互，或通过 [Scroll.of] 在正文中读取。
///
/// 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边，
/// 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层，
/// 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。
/// 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。
/// 需要折叠头这类先于正文消费位移的效果时，用 NestedScroll 包住本组件。
/// 支持 [scrollbar] 和 [refresher]，未指定时读取 [Components.instance]。
class Scroll extends StatefulWidget {
  /// 把多个控件放进同一个滚动区域。普通控件和按需创建的列表、网格可以一起滚动。
  const Scroll({
    super.key,
    required this.children,
    this.builder,
    this.scrollAxis = .vertical,
    this.reverse = false,
    this.overflowX = false,
    this.overflowY = false,
    this.padding = .zero,
    this.spacing = 0,
    this.paintOrder = .lastIsTop,
    this.clipBehavior = .hardEdge,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.restorationId,
    this.pinToEnd = false,
    this.physics,
    this.scrollBehavior,
    this.primary,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.hitTestBehavior = .opaque,
    this.semanticChildCount,
    this.scrollbar,
    this.overscrollBuilder,
    this.onRefresh,
    this.refresher,
  }) : child = null,
       _viewportType = VirtualViewport,
       viewportBuilder = _virtualViewport,
       assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 滚动一个普通控件，例如表单、图片或画布。需要按需创建列表项时请用默认构造。
  const Scroll.single({
    super.key,
    required Widget this.child,
    this.builder,
    this.scrollAxis = .vertical,
    this.reverse = false,
    this.overflowX = false,
    this.overflowY = false,
    this.padding = .zero,
    this.clipBehavior = .hardEdge,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.restorationId,
    this.pinToEnd = false,
    this.physics,
    this.scrollBehavior,
    this.primary,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.semanticChildCount,
    this.scrollbar,
    this.overscrollBuilder,
    this.onRefresh,
    this.refresher,
    this.hitTestBehavior = .opaque,
  }) : _viewportType = SingleViewport,
       viewportBuilder = _singleViewport,
       children = const [],
       spacing = 0,
       paintOrder = .lastIsTop,
       assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 自定义滚动区域的布局，例如只绘制可见行列、同时保留固定列的表格。
  /// 通过 [viewportBuilder] 获取滚动位置，布局时用 [ScrollState.applyDimensions] 告诉宿主内容有多大。
  const Scroll.viewport({
    super.key,
    required this.viewportBuilder,
    this.builder,
    this.scrollAxis = .vertical,
    this.reverse = false,
    this.overflowX = false,
    this.overflowY = false,
    this.clipBehavior = .hardEdge,
    this.initialPixels = 0,
    this.keepOffset = true,
    this.restorationId,
    this.pinToEnd = false,
    this.physics,
    this.scrollBehavior,
    this.primary,
    this.dragStartBehavior = .start,
    this.keyboardDismissBehavior,
    this.hitTestBehavior = .opaque,
    this.semanticChildCount,
    this.scrollbar,
    this.overscrollBuilder,
    this.onRefresh,
    this.refresher,
  }) : child = null,
       _viewportType = CustomViewport,
       padding = .zero,
       children = const [],
       spacing = 0,
       paintOrder = .lastIsTop,
       assert(initialPixels > double.negativeInfinity && initialPixels < double.infinity),
       assert(onRefresh == null || !reverse, '反向列表不支持下拉刷新'),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  /// 按顺序排列的内容，可以混放普通控件和虚拟列表。只有默认构造使用这个列表。
  final List<Widget> children;

  /// [Scroll.single] 滚动的那一个控件，例如一整张表单。
  final Widget? child;

  /// 决定滚动区域里显示什么。默认构造和 [Scroll.single] 已分别指定混排和单盒布局。
  /// 使用 [Scroll.viewport] 时，在这里返回自己的布局控件，利用传入的 [ScrollState]
  /// 读取滚动位置、提交内容尺寸。滚动时不会逐帧调用此回调。
  ///
  /// 内置构建器使用本层的配置，不要把它传给另一个 Scroll。
  final Widget Function(BuildContext context, ScrollState state) viewportBuilder;

  /// 在滚动区域外放固定内容，例如不随列表滚动的工具栏。
  /// 把回调收到的 `viewport` 放回布局中；需要跟着内容滚动的留白请用 [padding]。
  final Widget Function(BuildContext context, Widget viewport)? builder;

  /// 内容默认从上往下排列。设为横向后可左右滚动；
  /// 设为 null 时，内容仍纵向排列，但可以同时往水平和竖直方向拖动。
  final Axis? scrollAxis;

  /// 反转滚动方向。例如竖向列表会从底部开始，向上排列。
  final bool reverse;

  /// 竖向滚动时，允许内容比窗口更宽，超出的部分可以左右滚动。
  final bool overflowX;

  /// 横向滚动时，允许内容比窗口更高，超出的部分可以上下滚动。
  final bool overflowY;

  /// 整组内容的内边距。它跟着内容滚动，不会缩小滚动条和裁剪区域。
  /// 只给某一个虚拟列表留白时，请设置那个列表的 `padding`。
  final EdgeInsetsGeometry padding;

  /// 默认构造中，相邻两个非空内容段之间的距离，不会加到列表中的每一行。
  final double spacing;

  /// 内容重叠时哪一段盖在上面。最上面的段优先接收点击。
  final VirtualPaintOrder paintOrder;

  /// 内容超出滚动窗口时如何裁剪。
  final Clip clipBehavior;

  /// 第一次显示且没有保存过位置时，从主轴起点滚过的逻辑像素数。
  final double initialPixels;

  /// 离开页面后，是否通过 PageStorage 记住上次停下的位置。
  final bool keepOffset;

  /// 用于系统状态恢复的标识。恢复到的位置优先于 PageStorage 和 [initialPixels]。
  final String? restorationId;

  /// 如果当前已经滚到末尾，追加内容后继续显示最新内容。用户往回看时不会强制跟随。
  final bool pinToEnd;

  /// 控制松手后怎样减速、到达边缘时能否回弹。不传时使用当前平台的默认行为。
  final ScrollPhysics? physics;

  /// 指定哪些设备可以拖动、哪些按键能切换滚动方向，以及使用哪个平台的默认行为。
  final ScrollBehavior? scrollBehavior;

  /// 设为 true 时，可以用方向键、Page Up、Page Down、Home 和 End 滚动。
  /// 即使内容不足一屏也可以拖动，但仍遵守 [physics] 对用户输入的限制。
  final bool? primary;

  /// 开始拖动时，从手指按下的位置还是从识别出拖动的位置计算位移。
  final DragStartBehavior dragStartBehavior;

  /// 设为 `ScrollViewKeyboardDismissBehavior.onDrag` 时，开始拖动就收起软键盘。
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// 决定点在滚动区域的空白处时，后面的控件能否收到点击。
  final HitTestBehavior hitTestBehavior;

  /// 读屏服务应报告的内容总数。例如带分隔线的列表只计算数据行。
  final int? semanticChildCount;

  /// 滚动条的外观和交互方式。默认跟随平台；不想显示时传入 [NoScrollbar]。
  final Scrollbar? scrollbar;

  /// 自定义拖到边缘后继续拉动时的视觉效果，例如拉伸内容。
  final Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  overscrollBuilder;

  /// 下拉到触发距离后松手时执行的刷新任务。任务完成后自动收起指示器；不传时关闭下拉刷新。
  final Future<void> Function()? onRefresh;

  /// 设置下拉刷新的外观和触发距离。只有提供 [onRefresh] 时才生效。
  /// 主动刷新请调用 [ScrollState.showRefresh]，只想收起指示器请调用 [ScrollState.closeRefresh]。
  final Refresher? refresher;

  // 识别视口是否换了类型。业务回调可以在每次构建时重新创建，不能用回调身份判断。
  final Type _viewportType;

  /// 查找包住 [context] 的最近一层 Scroll，没有时返回 null。
  /// 指定 [axis] 可以跳过不支持该方向的滚动区域，例如在横向列表里找外层竖向页面。
  static ScrollState? maybeOf(BuildContext context, {Axis? axis}) {
    var state = context.findAncestorStateOfType<ScrollState>();
    while (state != null && axis != null && state._enabled(axis) == null) {
      state = state.context.findAncestorStateOfType<ScrollState>();
    }
    return state;
  }

  /// 取得当前控件所在的 [ScrollState]。找不到时会报错；不确定外层有没有 Scroll 时用 [maybeOf]。
  /// 只读取状态不会让控件随滚动重建，需要实时位置时监听 [ScrollState.offsetListenable]。
  static ScrollState of(BuildContext context) =>
      maybeOf(context) ?? (throw FlutterError('Scroll.of 找不到外层 Scroll，请传入滚动区域内控件的 BuildContext：$context'));

  /// 滚动页面，让 [context] 对应的控件出现在屏幕上。
  ///
  /// 例如，表单校验失败时，把第一个出错的输入框滚到页面中间：
  /// ```dart
  /// final target = fieldKey.currentContext;
  /// if (target != null) {
  ///   await Scroll.reveal(target, alignment: .5);
  /// }
  /// ```
  ///
  /// 传入的是目标控件的 context，不是页面或 Scroll 自己的 context。
  /// 如果输入框在可滚动的面板里，面板又在长页面里，会先滚面板，再滚页面。
  /// 默认立即滚动；设置 [duration] 后，每一层依次执行动画。
  ///
  /// [alignment] 默认为 0，即使目标已经可见也会尽量对齐起点。普通竖向列表中，
  /// 0、0.5、1 分别表示顶部、居中、底部。找不到外层 Scroll 时，交给 Flutter 的
  /// [RenderObject.showOnScreen] 处理。
  ///
  /// 只让某一层滚动、且目标可见时不再移动，用 [ScrollState.ensureVisible]。
  /// 虚拟列表中还没创建的行没有 context，请用 [ScrollState.jumpToIndex]。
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

  static Widget _virtualViewport(BuildContext context, ScrollState state) {
    final view = state.widget;
    final children = view.children;
    final spacing = children.length > 1 ? view.spacing : 0.0;
    if (!spacing.isFinite || spacing < 0) {
      throw ArgumentError.value(spacing, 'spacing', '列表间距必须非负且有限');
    }
    return VirtualViewport(
      config: state._viewportConfig,
      refresh: state._indicator,
      segments: children,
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

  @override
  ScrollState createState() => .new();
}
