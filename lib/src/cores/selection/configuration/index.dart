import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

import '../../../components/index.dart' show ElComponentProvider;
import '../../div/index.dart' show ElView, ElStyle;
import '../../menu/index.dart' show ElMenu, ElMenuItem;
import '../../popup/geometry.dart' show ElPopupGeometry;

part 'default/common.dart';
part 'default/handle.dart';
part 'default/android/handle.dart';
part 'default/ios/handle.dart';
part 'default/android/magnifier.dart';
part 'default/ios/magnifier.dart';

/// 句柄外观与本地几何，宿主统一负责热区、拖动、定位与端点换边。
///
/// anchor 对齐文字端点；hitRect 可以超出 size，返回 null 时整个热区也不创建。
typedef ElSelectionHandle = ({
  Widget child,
  Size size,
  Offset anchor,
  Rect hitRect,
});

/// 放大镜外观与全局矩形，宿主统一负责跟随、采样同步、遮挡与进退场。
typedef ElSelectionMagnifier = ({Widget child, Rect rect});

/// 文本选区、编辑器和对象框选共用的边缘滚动参数。
@immutable
class ElSelectionAutoScrollConfig {
  /// 创建。
  const ElSelectionAutoScrollConfig({
    required this.beltExtent,
    this.horizontalBeltExtent,
    required this.speedRampExtent,
    required this.maxFrameDelta,
    this.minFrameDelta = 0.0,
  });

  /// 文档与编辑器的默认横向感应带宽度，单位为逻辑像素。
  static const double defaultHorizontalBeltExtent = 40.0;

  /// 触摸默认：纵向内侧 100、横向内侧 40 逻辑像素起滚，60Hz 下每帧 4 至 132 像素。
  static const ElSelectionAutoScrollConfig touch = ElSelectionAutoScrollConfig(
    beltExtent: 100.0,
    horizontalBeltExtent: defaultHorizontalBeltExtent,
    speedRampExtent: 150.0,
    maxFrameDelta: 132.0,
    minFrameDelta: 4.0,
  );

  /// 对象框选鼠标默认：内侧 20 逻辑像素起滚，60Hz 下每帧 5 至 1000 像素。
  static const ElSelectionAutoScrollConfig mouse = ElSelectionAutoScrollConfig(
    beltExtent: 20.0,
    speedRampExtent: 100.0,
    maxFrameDelta: 1000.0,
    minFrameDelta: 5.0,
  );

  /// 文档鼠标默认：纵向内侧 20、横向内侧 40 逻辑像素起滚。
  static final documentMouse = mouse.withBeltExtents(
    horizontal: defaultHorizontalBeltExtent,
  );

  /// 边缘感应带宽度（逻辑像素）：指针进入视口主轴两端 **内侧** 该距离即开始
  /// 自动滚动；越出视口后深度继续累计（继续加速直至封顶）。
  final double beltExtent;

  /// 横向感应带宽度，沿用 [beltExtent] 时为 null。
  final double? horizontalBeltExtent;

  /// 读取指定轴向的感应带宽度。
  double beltExtentFor(Axis axis) =>
      axis == Axis.horizontal ? horizontalBeltExtent ?? beltExtent : beltExtent;

  /// 单独覆盖两轴感应带，保留当前的速度曲线与未指定的轴。
  ElSelectionAutoScrollConfig withBeltExtents({
    double? vertical,
    double? horizontal,
  }) {
    if (vertical == null && horizontal == null) return this;
    return ElSelectionAutoScrollConfig(
      beltExtent: vertical ?? beltExtent,
      horizontalBeltExtent: horizontal ?? beltExtentFor(Axis.horizontal),
      speedRampExtent: speedRampExtent,
      maxFrameDelta: maxFrameDelta,
      minFrameDelta: minFrameDelta,
    );
  }

  /// 加速斜坡长度（逻辑像素）：深度达到该值时到满速（曲线为二次 ease-in）。
  final double speedRampExtent;

  /// 满速（逻辑像素 / 帧，60fps 基准）。
  final double maxFrameDelta;

  /// 起步速度（逻辑像素 / 帧，60fps 基准）：刚越过感应带内边界即按此速度
  /// 滚动，曲线在 [minFrameDelta, maxFrameDelta] 区间内加速。默认 0（自定义
  /// 配置向后兼容；touch / mouse 预设有各自下限）。
  final double minFrameDelta;

  @override
  bool operator ==(Object other) {
    return other is ElSelectionAutoScrollConfig &&
        other.beltExtent == beltExtent &&
        other.beltExtentFor(Axis.horizontal) ==
            beltExtentFor(Axis.horizontal) &&
        other.speedRampExtent == speedRampExtent &&
        other.maxFrameDelta == maxFrameDelta &&
        other.minFrameDelta == minFrameDelta;
  }

  @override
  int get hashCode => Object.hash(
    beltExtent,
    beltExtentFor(Axis.horizontal),
    speedRampExtent,
    maxFrameDelta,
    minFrameDelta,
  );
}

/// 移动端长按进入选中模式时的初始选中粒度。
enum LongPressSelection {
  /// 命中词。
  word,

  /// 命中参与者的整段内容。
  paragraph,
}

/// 文档与编辑器统一的交互策略和附属控件行为。
///
/// 默认提供平台句柄、放大镜、移动工具条与桌面菜单。
/// 应用通过 [ElSelectionConfiguration] 注入自定义行为。
/// 构建函数返回 `null` 时关闭对应外观、热区与遮挡。
/// 自定义行为只需返回外观和几何，选区宿主管理 Overlay、手势与焦点。
@immutable
class ElSelectionBehavior {
  /// 创建使用平台默认附属控件的选区交互与外观行为。
  const ElSelectionBehavior({
    this.verticalAutoScrollBeltExtent,
    this.horizontalAutoScrollBeltExtent,
    this.dragThreshold,
    this.longPressDelay,
    this.longPressSelection,
    this.longPressAutoScrollThreshold,
    this.clearOnTapOutside,
    this.clearOnEsc,
    this.showHandles,
    this.showMagnifier,
    this.showToolbar,
    this.longPressHaptics,
    this.handleHaptics,
    this.touchAutoScroll,
    this.mouseAutoScroll,
    this.hideHandlesWhileScrolling,
    this.hideDraggedHandle,
    this.hideHandleBehindMagnifier,
  }) : assert(
         verticalAutoScrollBeltExtent == null ||
             verticalAutoScrollBeltExtent >= 0 &&
                 verticalAutoScrollBeltExtent < double.infinity,
       ),
       assert(
         horizontalAutoScrollBeltExtent == null ||
             horizontalAutoScrollBeltExtent >= 0 &&
                 horizontalAutoScrollBeltExtent < double.infinity,
       );

  /// 纵向边缘自动滚动感应距离；0 表示越出视口才滚动。
  /// 未指定时文档沿用触摸 100、鼠标 20，编辑器沿用 0。
  final double? verticalAutoScrollBeltExtent;

  /// 横向边缘自动滚动感应距离；未指定时为 40 逻辑像素。
  final double? horizontalAutoScrollBeltExtent;

  bool get _mobile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.fuchsia ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// 是否允许请求右键菜单，局部 copyWith 可关闭此入口。
  bool get contextMenuEnabled => true;

  /// 精确指针按字符、词和段落扩展，触摸通过长按进入范围选择。
  Set<PointerDeviceKind> get precisePointerKinds => const {
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };

  /// 桌面编辑器在已有选区外按下时立即定位光标。
  bool get placeCaretOutsideRangeOnMouseDown => !_mobile;

  /// 原生移动编辑器支持拖动折叠光标。
  bool get touchCaretDrag => !kIsWeb && _mobile;

  /// 鼠标拖选确认阈值。
  final double? dragThreshold;

  /// 触摸长按进入选中模式的延时。
  final Duration? longPressDelay;

  /// 长按进入选中时的初始粒度。
  final LongPressSelection? longPressSelection;

  /// 长按激活后开启边缘自动滚动所需的累计移动距离。
  final double? longPressAutoScrollThreshold;

  /// 点击空白是否清空选区。
  final bool? clearOnTapOutside;

  /// Esc 是否清空选区。
  final bool? clearOnEsc;

  /// 是否允许构建选区句柄，null 沿用平台策略，桌面默认关闭。
  ///
  /// 仍需通过宿主显隐开关与会话状态，且 ElSelectionBehavior 提供实际外观；Web 不构建。
  final bool? showHandles;

  /// 是否允许构建放大镜，null 沿用平台策略，显隐口径同 [showHandles]。
  final bool? showMagnifier;

  /// 是否构建移动端浮动工具条。null 落 [resolveShowToolbar] 的形态默认
  /// （移动形态构建、桌面形态不构建、Web 恒不构建）。
  final bool? showToolbar;

  /// 长按建立选区时是否触发触觉反馈。
  final bool? longPressHaptics;

  /// handle 或长按拖动中端点变化时是否触发触觉反馈。
  final bool? handleHaptics;

  /// 触摸拖选的边缘自动滚动配置。
  final ElSelectionAutoScrollConfig? touchAutoScroll;

  /// 鼠标拖选的边缘自动滚动配置。
  final ElSelectionAutoScrollConfig? mouseAutoScroll;

  /// 滚动期间是否隐藏 handles。
  final bool? hideHandlesWhileScrolling;

  /// handle 拖动期间是否隐藏被拖动的 handle。
  final bool? hideDraggedHandle;

  /// magnifier 与 handle 相交时是否隐藏 handle。
  final bool? hideHandleBehindMagnifier;

  /// 解析鼠标拖选确认阈值。
  double resolveDragThreshold(BuildContext context, {bool editable = false}) =>
      dragThreshold ?? (editable ? 10.0 : 4.0);

  /// 解析触摸长按延时。
  Duration resolveLongPressDelay(BuildContext context) =>
      longPressDelay ??
      Duration(
        milliseconds: defaultTargetPlatform == TargetPlatform.iOS ? 500 : 400,
      );

  /// 解析长按初始粒度。
  LongPressSelection resolveLongPressSelection(BuildContext context) =>
      longPressSelection ?? LongPressSelection.word;

  /// 解析长按自动滚动门槛。
  double resolveLongPressAutoScrollThreshold(
    BuildContext context, {
    bool editable = false,
  }) => longPressAutoScrollThreshold ?? (editable ? 0.0 : 100.0);

  /// 解析点击空白清空策略。
  bool resolveClearOnTapOutside(
    BuildContext context, {
    bool editable = false,
  }) => clearOnTapOutside ?? !editable;

  /// 解析 Esc 清空策略。
  bool resolveClearOnEsc(BuildContext context, {bool editable = false}) =>
      clearOnEsc ?? !editable;

  /// 解析长按建立选区时的触觉反馈策略。
  bool resolveLongPressHaptics(BuildContext context) =>
      longPressHaptics ?? _mobile;

  /// 解析拖动端点变化时的触觉反馈策略。
  bool resolveHandleHaptics(BuildContext context) => handleHaptics ?? false;

  /// 解析触摸边缘自动滚动配置。
  ElSelectionAutoScrollConfig resolveTouchAutoScroll(
    BuildContext context, {
    bool editable = false,
  }) => (touchAutoScroll ?? ElSelectionAutoScrollConfig.touch).withBeltExtents(
    vertical: verticalAutoScrollBeltExtent ?? (editable ? 0.0 : null),
    horizontal: horizontalAutoScrollBeltExtent,
  );

  /// 解析鼠标边缘自动滚动配置。
  ElSelectionAutoScrollConfig resolveMouseAutoScroll(
    BuildContext context, {
    bool editable = false,
  }) => (mouseAutoScroll ?? ElSelectionAutoScrollConfig.documentMouse)
      .withBeltExtents(
        vertical: verticalAutoScrollBeltExtent ?? (editable ? 0.0 : null),
        horizontal: horizontalAutoScrollBeltExtent,
      );

  /// 解析滚动期间隐藏 handles 的策略。
  bool resolveHideHandlesWhileScrolling(BuildContext context) =>
      hideHandlesWhileScrolling ??
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.fuchsia);

  /// 解析拖动期间隐藏目标 handle 的策略。
  bool resolveHideDraggedHandle(
    BuildContext context, {
    bool editable = false,
  }) => hideDraggedHandle ?? (editable || _mobile);

  /// 解析 magnifier 遮挡 handle 时的隐藏策略。
  bool resolveHideHandleBehindMagnifier(BuildContext context) =>
      hideHandleBehindMagnifier ??
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.fuchsia);

  /// 解析句柄构建开关，基类默认允许，桌面子类默认关闭；Web 限制由宿主处理。
  bool resolveShowHandles(BuildContext context, {bool editable = false}) =>
      showHandles ?? (editable || _mobile);

  /// 解析 magnifier 构建开关，口径同 [resolveShowHandles]。
  bool resolveShowMagnifier(BuildContext context, {bool editable = false}) =>
      showMagnifier ?? (editable || _mobile);

  /// 解析移动端浮动工具条构建开关，口径同 [resolveShowHandles]。
  bool resolveShowToolbar(BuildContext context, {bool editable = false}) =>
      showToolbar ?? (editable || _mobile);

  /// 当前指针种类是否可以拖动 handle。
  ///
  /// handles 只在移动档选区出现，任何能到达它的 pointer 都应能拖（Chrome
  /// DevTools / AOSP 外接鼠标同款）。默认全收；曾经的"排除 mouse"是
  /// mouse 恒桌面档的旧世界残留——dragDevices 注入 mouse 后 Windows 上
  /// 句柄完全拖不动（2026-07-29 实测报障）。
  bool acceptsHandlePointer(PointerDeviceKind kind) => true;

  /// 长按选择正式开始时调用。
  void onLongPressStart(PointerDeviceKind kind) {}

  /// handle 拖动开始时调用。
  void onHandleDragStart(
    TextSelectionHandleType type,
    PointerDeviceKind kind,
  ) {}

  /// 被拖端点发生变化时调用。
  void onHandleSelectionChanged(TextSelectionHandleType type) {}

  /// handle 拖动结束或异常中断时调用。
  void onHandleDragEnd(TextSelectionHandleType type) {}

  /// 基于当前实现覆写交互参数与附属控件开关；未指定项沿用原行为。
  ///
  /// 控件开关为 true 时保留原构建函数，不能开启原行为未实现的控件。
  ElSelectionBehavior copyWith({
    bool? handles,
    bool? magnifier,
    bool? toolbar,
    bool? contextMenu,
    double? verticalAutoScrollBeltExtent,
    double? horizontalAutoScrollBeltExtent,
    double? dragThreshold,
    Duration? longPressDelay,
    LongPressSelection? longPressSelection,
    double? longPressAutoScrollThreshold,
    bool? clearOnTapOutside,
    bool? clearOnEsc,
    bool? showHandles,
    bool? showMagnifier,
    bool? showToolbar,
    bool? longPressHaptics,
    bool? handleHaptics,
    ElSelectionAutoScrollConfig? touchAutoScroll,
    ElSelectionAutoScrollConfig? mouseAutoScroll,
    bool? hideHandlesWhileScrolling,
    bool? hideDraggedHandle,
    bool? hideHandleBehindMagnifier,
  }) => _WrappedSelectionBehavior(
    delegate: this,
    verticalAutoScrollBeltExtent: verticalAutoScrollBeltExtent,
    horizontalAutoScrollBeltExtent: horizontalAutoScrollBeltExtent,
    dragThreshold: dragThreshold,
    longPressDelay: longPressDelay,
    longPressSelection: longPressSelection,
    longPressAutoScrollThreshold: longPressAutoScrollThreshold,
    clearOnTapOutside: clearOnTapOutside,
    clearOnEsc: clearOnEsc,
    showHandles: showHandles,
    showMagnifier: showMagnifier,
    showToolbar: showToolbar,
    longPressHaptics: longPressHaptics,
    handleHaptics: handleHaptics,
    touchAutoScroll: touchAutoScroll,
    mouseAutoScroll: mouseAutoScroll,
    hideHandlesWhileScrolling: hideHandlesWhileScrolling,
    hideDraggedHandle: hideDraggedHandle,
    hideHandleBehindMagnifier: hideHandleBehindMagnifier,
    handles: handles ?? true,
    magnifier: magnifier ?? true,
    toolbar: toolbar ?? true,
    contextMenu: contextMenu ?? true,
  );

  /// 同类型的新行为是否需要通知选区宿主；有参数的子类可按字段比较。
  bool shouldNotify(covariant ElSelectionBehavior oldDelegate) => true;

  /// 用视觉尺寸和锚点创建句柄几何，统一扩展最小点击区域。
  ///
  /// 需要不规则热区时也可直接返回 [ElSelectionHandle]。
  static ElSelectionHandle createHandle({
    required Widget child,
    required Size size,
    required Offset anchor,
    Size minimumHitSize = const Size.square(44),
  }) => (
    child: child,
    size: size,
    anchor: anchor,
    hitRect: Rect.fromCenter(
      center: size.center(Offset.zero),
      width: math.max(minimumHitSize.width, size.width),
      height: math.max(minimumHitSize.height, size.height),
    ),
  );

  /// 创建共用的放大镜，统一安全区避让和全局采样坐标换算。
  ///
  /// 调用方只需指定尺寸、期望中心和镜框样式。默认采样当前行内的手指横坐标；
  /// focalPoint 可根据最终避让后的矩形提供其他全局采样点。
  /// 返回的同一矩形用于实际定位与句柄遮挡判断。
  static ElSelectionMagnifier createMagnifier(
    BuildContext context,
    MagnifierInfo info, {
    required Size size,
    required Offset center,
    required MagnifierDecoration decoration,
    double magnificationScale = 1,
    double horizontalMargin = 0,
    Offset Function(Rect rect)? focalPoint,
    Clip clipBehavior = Clip.none,
    Widget? child,
  }) {
    final media = MediaQuery.of(context);
    final viewport = ElPopupGeometry.viewport(media.size, media);
    final left = math.max(viewport.left, horizontalMargin);
    final right = math.max(
      left,
      math.min(viewport.right, media.size.width - horizontalMargin) -
          size.width,
    );
    final top = viewport.top;
    final bottom = math.max(top, viewport.bottom - size.height);
    final rect = Rect.fromLTWH(
      (center.dx - size.width / 2).clamp(left, right),
      (center.dy - size.height / 2).clamp(top, bottom),
      size.width,
      size.height,
    );
    final sample =
        focalPoint?.call(rect) ??
        Offset(
          info.globalGesturePosition.dx.clamp(
            info.currentLineBoundaries.left,
            info.currentLineBoundaries.right,
          ),
          info.currentLineBoundaries.center.dy,
        );
    return (
      rect: rect,
      child: RawMagnifier(
        size: size,
        magnificationScale: magnificationScale,
        focalPointOffset: sample - rect.center,
        clipBehavior: clipBehavior,
        decoration: decoration,
        child: child,
      ),
    );
  }

  /// 放大镜进退场时长，iOS 为 150 毫秒，其余平台立即显示。
  Duration get magnifierDuration => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => const Duration(milliseconds: 150),
    _ => Duration.zero,
  };

  /// 放大镜位置跟随时长，镜框与采样始终使用同一帧的几何。
  Duration get magnifierMovementDuration => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => const Duration(milliseconds: 45),
    _ => const Duration(milliseconds: 100),
  };

  /// 放大镜位置跟随曲线。
  Curve get magnifierMovementCurve => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => Curves.linear,
    _ => Curves.easeOut,
  };

  /// 是否同时平滑横坐标；为 false 时横向直接跟手，仅平滑纵向。
  bool get magnifierTrackHorizontal =>
      defaultTargetPlatform == TargetPlatform.iOS;

  /// 浮动工具条入场时长，零表示立即显示。
  Duration get toolbarDuration => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => Duration.zero,
    _ => const Duration(milliseconds: 195),
  };

  /// 浮动工具条退场时长。
  Duration get toolbarExitDuration => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => Duration.zero,
    _ => const Duration(milliseconds: 110),
  };

  /// collapsed 为光标水滴，left/right 为选区端点。
  ElSelectionHandle? buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double lineHeight,
    Color color,
  ) => _buildDefaultHandle(context, type, lineHeight, color);

  /// 构建平台默认放大镜，应用可覆写为自定义外观。
  ///
  /// [info] 已经过底层跟随处理；返回 `null` 时立即清除遮挡并停止对应动画。
  ElSelectionMagnifier? buildMagnifier(
    BuildContext context,
    MagnifierInfo info, {
    required double animationValue,
  }) => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => _buildIosMagnifier(
      context,
      info,
      animationValue: animationValue,
    ),
    _ => _buildAndroidMagnifier(context, info, animationValue: animationValue),
  };

  /// 浮动工具条本体，底层负责动作、定位、关闭与焦点保留。
  ///
  /// 返回 null 时不查询系统文字处理动作，不创建工具条定位和交互。
  Widget? buildToolbar(
    BuildContext context,
    List<ContextMenuButtonItem> items, {
    required bool isAbove,
  }) => null;
  // items.isEmpty ? null : ElFloatingToolbar(items: items, isAbove: isAbove);

  /// 右键菜单本体，与浮动工具条独立启停；底层负责定位和菜单生命周期。
  ///
  /// 桌面菜单接管键盘导航，移动端沿用工具条。返回 null 时不打开菜单。
  Widget? buildContextMenu(
    BuildContext context,
    List<ContextMenuButtonItem> items, {
    required bool isAbove,
  }) {
    if (items.isEmpty) return null;
    return _mobile ? buildToolbar(context, items, isAbove: isAbove) : _DesktopSelectionMenu(items);
  }
}

/// 为文档选区和编辑器注入句柄、放大镜及工具栏外观。
///
/// 选区宿主通过 [of] 读取最近的注入，缺省使用 [ElSelectionBehavior] 的平台实现。
/// 继承 [InheritedTheme]，使捕获主题的 Overlay 同时保留打开位置的注入。
class ElSelectionConfiguration extends InheritedTheme {
  /// 安装选区行为；局部调整可先读取祖先行为，再调用 copyWith。
  const ElSelectionConfiguration({
    super.key,
    required this.behavior,
    required super.child,
  });

  /// 子树共用的选区行为，构建控件时使用实际调用处的上下文。
  final ElSelectionBehavior behavior;

  /// 读取最近的选区行为并订阅变化，未注入时使用默认行为。
  static ElSelectionBehavior of(BuildContext context) =>
      maybeOf(context) ?? const ElSelectionBehavior();

  /// 读取最近的显式选区行为，未注入时返回 null。
  static ElSelectionBehavior? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ElSelectionConfiguration>()
      ?.behavior;

  @override
  bool updateShouldNotify(ElSelectionConfiguration oldWidget) =>
      behavior.runtimeType != oldWidget.behavior.runtimeType ||
      (behavior != oldWidget.behavior &&
          behavior.shouldNotify(oldWidget.behavior));

  @override
  Widget wrap(BuildContext context, Widget child) =>
      ElSelectionConfiguration(behavior: behavior, child: child);
}

/// 开关仅拦截对应构建入口，其余几何、时序与外观均委托原行为。
class _WrappedSelectionBehavior extends ElSelectionBehavior {
  const _WrappedSelectionBehavior({
    required this.delegate,
    super.verticalAutoScrollBeltExtent,
    super.horizontalAutoScrollBeltExtent,
    super.dragThreshold,
    super.longPressDelay,
    super.longPressSelection,
    super.longPressAutoScrollThreshold,
    super.clearOnTapOutside,
    super.clearOnEsc,
    super.showHandles,
    super.showMagnifier,
    super.showToolbar,
    super.longPressHaptics,
    super.handleHaptics,
    super.touchAutoScroll,
    super.mouseAutoScroll,
    super.hideHandlesWhileScrolling,
    super.hideDraggedHandle,
    super.hideHandleBehindMagnifier,
    required this.handles,
    required this.magnifier,
    required this.toolbar,
    required this.contextMenu,
  });

  final ElSelectionBehavior delegate;
  final bool handles;
  final bool magnifier;
  final bool toolbar;
  final bool contextMenu;

  @override
  ElSelectionBehavior copyWith({
    bool? handles,
    bool? magnifier,
    bool? toolbar,
    bool? contextMenu,
    double? verticalAutoScrollBeltExtent,
    double? horizontalAutoScrollBeltExtent,
    double? dragThreshold,
    Duration? longPressDelay,
    LongPressSelection? longPressSelection,
    double? longPressAutoScrollThreshold,
    bool? clearOnTapOutside,
    bool? clearOnEsc,
    bool? showHandles,
    bool? showMagnifier,
    bool? showToolbar,
    bool? longPressHaptics,
    bool? handleHaptics,
    ElSelectionAutoScrollConfig? touchAutoScroll,
    ElSelectionAutoScrollConfig? mouseAutoScroll,
    bool? hideHandlesWhileScrolling,
    bool? hideDraggedHandle,
    bool? hideHandleBehindMagnifier,
  }) => _WrappedSelectionBehavior(
    delegate: delegate,
    verticalAutoScrollBeltExtent:
        verticalAutoScrollBeltExtent ?? super.verticalAutoScrollBeltExtent,
    horizontalAutoScrollBeltExtent:
        horizontalAutoScrollBeltExtent ?? super.horizontalAutoScrollBeltExtent,
    dragThreshold: dragThreshold ?? super.dragThreshold,
    longPressDelay: longPressDelay ?? super.longPressDelay,
    longPressSelection: longPressSelection ?? super.longPressSelection,
    longPressAutoScrollThreshold:
        longPressAutoScrollThreshold ?? super.longPressAutoScrollThreshold,
    clearOnTapOutside: clearOnTapOutside ?? super.clearOnTapOutside,
    clearOnEsc: clearOnEsc ?? super.clearOnEsc,
    showHandles: showHandles ?? super.showHandles,
    showMagnifier: showMagnifier ?? super.showMagnifier,
    showToolbar: showToolbar ?? super.showToolbar,
    longPressHaptics: longPressHaptics ?? super.longPressHaptics,
    handleHaptics: handleHaptics ?? super.handleHaptics,
    touchAutoScroll: touchAutoScroll ?? super.touchAutoScroll,
    mouseAutoScroll: mouseAutoScroll ?? super.mouseAutoScroll,
    hideHandlesWhileScrolling:
        hideHandlesWhileScrolling ?? super.hideHandlesWhileScrolling,
    hideDraggedHandle: hideDraggedHandle ?? super.hideDraggedHandle,
    hideHandleBehindMagnifier:
        hideHandleBehindMagnifier ?? super.hideHandleBehindMagnifier,
    handles: handles ?? this.handles,
    magnifier: magnifier ?? this.magnifier,
    toolbar: toolbar ?? this.toolbar,
    contextMenu: contextMenu ?? this.contextMenu,
  );

  @override
  bool shouldNotify(covariant _WrappedSelectionBehavior oldDelegate) =>
      verticalAutoScrollBeltExtent !=
          oldDelegate.verticalAutoScrollBeltExtent ||
      horizontalAutoScrollBeltExtent !=
          oldDelegate.horizontalAutoScrollBeltExtent ||
      dragThreshold != oldDelegate.dragThreshold ||
      longPressDelay != oldDelegate.longPressDelay ||
      longPressSelection != oldDelegate.longPressSelection ||
      longPressAutoScrollThreshold !=
          oldDelegate.longPressAutoScrollThreshold ||
      clearOnTapOutside != oldDelegate.clearOnTapOutside ||
      clearOnEsc != oldDelegate.clearOnEsc ||
      showHandles != oldDelegate.showHandles ||
      showMagnifier != oldDelegate.showMagnifier ||
      showToolbar != oldDelegate.showToolbar ||
      longPressHaptics != oldDelegate.longPressHaptics ||
      handleHaptics != oldDelegate.handleHaptics ||
      touchAutoScroll != oldDelegate.touchAutoScroll ||
      mouseAutoScroll != oldDelegate.mouseAutoScroll ||
      hideHandlesWhileScrolling != oldDelegate.hideHandlesWhileScrolling ||
      hideDraggedHandle != oldDelegate.hideDraggedHandle ||
      hideHandleBehindMagnifier != oldDelegate.hideHandleBehindMagnifier ||
      handles != oldDelegate.handles ||
      magnifier != oldDelegate.magnifier ||
      toolbar != oldDelegate.toolbar ||
      contextMenu != oldDelegate.contextMenu ||
      delegate.runtimeType != oldDelegate.delegate.runtimeType ||
      (delegate != oldDelegate.delegate &&
          delegate.shouldNotify(oldDelegate.delegate));

  @override
  double? get verticalAutoScrollBeltExtent =>
      super.verticalAutoScrollBeltExtent ??
      delegate.verticalAutoScrollBeltExtent;

  @override
  double? get horizontalAutoScrollBeltExtent =>
      super.horizontalAutoScrollBeltExtent ??
      delegate.horizontalAutoScrollBeltExtent;

  @override
  double? get dragThreshold => super.dragThreshold ?? delegate.dragThreshold;

  @override
  Duration? get longPressDelay =>
      super.longPressDelay ?? delegate.longPressDelay;

  @override
  LongPressSelection? get longPressSelection =>
      super.longPressSelection ?? delegate.longPressSelection;

  @override
  double? get longPressAutoScrollThreshold =>
      super.longPressAutoScrollThreshold ??
      delegate.longPressAutoScrollThreshold;

  @override
  bool? get clearOnTapOutside =>
      super.clearOnTapOutside ?? delegate.clearOnTapOutside;

  @override
  bool? get clearOnEsc => super.clearOnEsc ?? delegate.clearOnEsc;

  @override
  bool? get showHandles =>
      handles ? (super.showHandles ?? delegate.showHandles) : false;

  @override
  bool? get showMagnifier =>
      magnifier ? (super.showMagnifier ?? delegate.showMagnifier) : false;

  @override
  bool? get showToolbar =>
      toolbar ? (super.showToolbar ?? delegate.showToolbar) : false;

  @override
  bool? get longPressHaptics =>
      super.longPressHaptics ?? delegate.longPressHaptics;

  @override
  bool? get handleHaptics => super.handleHaptics ?? delegate.handleHaptics;

  @override
  ElSelectionAutoScrollConfig? get touchAutoScroll =>
      super.touchAutoScroll ?? delegate.touchAutoScroll;

  @override
  ElSelectionAutoScrollConfig? get mouseAutoScroll =>
      super.mouseAutoScroll ?? delegate.mouseAutoScroll;

  @override
  bool? get hideHandlesWhileScrolling =>
      super.hideHandlesWhileScrolling ?? delegate.hideHandlesWhileScrolling;

  @override
  bool? get hideDraggedHandle =>
      super.hideDraggedHandle ?? delegate.hideDraggedHandle;

  @override
  bool? get hideHandleBehindMagnifier =>
      super.hideHandleBehindMagnifier ?? delegate.hideHandleBehindMagnifier;

  @override
  bool get contextMenuEnabled => contextMenu && delegate.contextMenuEnabled;

  @override
  Set<PointerDeviceKind> get precisePointerKinds =>
      delegate.precisePointerKinds;

  @override
  bool get placeCaretOutsideRangeOnMouseDown =>
      delegate.placeCaretOutsideRangeOnMouseDown;

  @override
  bool get touchCaretDrag => delegate.touchCaretDrag;

  @override
  bool acceptsHandlePointer(PointerDeviceKind kind) =>
      delegate.acceptsHandlePointer(kind);

  @override
  void onLongPressStart(PointerDeviceKind kind) =>
      delegate.onLongPressStart(kind);

  @override
  void onHandleDragStart(
    TextSelectionHandleType type,
    PointerDeviceKind kind,
  ) => delegate.onHandleDragStart(type, kind);

  @override
  void onHandleSelectionChanged(TextSelectionHandleType type) =>
      delegate.onHandleSelectionChanged(type);

  @override
  void onHandleDragEnd(TextSelectionHandleType type) =>
      delegate.onHandleDragEnd(type);

  @override
  double resolveDragThreshold(BuildContext context, {bool editable = false}) =>
      super.dragThreshold == null
      ? delegate.resolveDragThreshold(context, editable: editable)
      : super.resolveDragThreshold(context, editable: editable);

  @override
  Duration resolveLongPressDelay(BuildContext context) =>
      super.longPressDelay == null
      ? delegate.resolveLongPressDelay(context)
      : super.resolveLongPressDelay(context);

  @override
  LongPressSelection resolveLongPressSelection(BuildContext context) =>
      super.longPressSelection == null
      ? delegate.resolveLongPressSelection(context)
      : super.resolveLongPressSelection(context);

  @override
  double resolveLongPressAutoScrollThreshold(
    BuildContext context, {
    bool editable = false,
  }) => super.longPressAutoScrollThreshold == null
      ? delegate.resolveLongPressAutoScrollThreshold(
          context,
          editable: editable,
        )
      : super.resolveLongPressAutoScrollThreshold(context, editable: editable);

  @override
  bool resolveClearOnTapOutside(
    BuildContext context, {
    bool editable = false,
  }) => super.clearOnTapOutside == null
      ? delegate.resolveClearOnTapOutside(context, editable: editable)
      : super.resolveClearOnTapOutside(context, editable: editable);

  @override
  bool resolveClearOnEsc(BuildContext context, {bool editable = false}) =>
      super.clearOnEsc == null
      ? delegate.resolveClearOnEsc(context, editable: editable)
      : super.resolveClearOnEsc(context, editable: editable);

  @override
  bool resolveShowHandles(BuildContext context, {bool editable = false}) =>
      !handles
      ? false
      : (super.showHandles == null
            ? delegate.resolveShowHandles(context, editable: editable)
            : super.resolveShowHandles(context, editable: editable));

  @override
  bool resolveShowMagnifier(BuildContext context, {bool editable = false}) =>
      !magnifier
      ? false
      : (super.showMagnifier == null
            ? delegate.resolveShowMagnifier(context, editable: editable)
            : super.resolveShowMagnifier(context, editable: editable));

  @override
  bool resolveShowToolbar(BuildContext context, {bool editable = false}) =>
      !toolbar
      ? false
      : (super.showToolbar == null
            ? delegate.resolveShowToolbar(context, editable: editable)
            : super.resolveShowToolbar(context, editable: editable));

  @override
  bool resolveLongPressHaptics(BuildContext context) =>
      super.longPressHaptics == null
      ? delegate.resolveLongPressHaptics(context)
      : super.resolveLongPressHaptics(context);

  @override
  bool resolveHandleHaptics(BuildContext context) => super.handleHaptics == null
      ? delegate.resolveHandleHaptics(context)
      : super.resolveHandleHaptics(context);

  @override
  ElSelectionAutoScrollConfig resolveTouchAutoScroll(
    BuildContext context, {
    bool editable = false,
  }) =>
      (super.touchAutoScroll == null
              ? delegate.resolveTouchAutoScroll(context, editable: editable)
              : super.resolveTouchAutoScroll(context, editable: editable))
          .withBeltExtents(
            vertical: verticalAutoScrollBeltExtent,
            horizontal: horizontalAutoScrollBeltExtent,
          );

  @override
  ElSelectionAutoScrollConfig resolveMouseAutoScroll(
    BuildContext context, {
    bool editable = false,
  }) =>
      (super.mouseAutoScroll == null
              ? delegate.resolveMouseAutoScroll(context, editable: editable)
              : super.resolveMouseAutoScroll(context, editable: editable))
          .withBeltExtents(
            vertical: verticalAutoScrollBeltExtent,
            horizontal: horizontalAutoScrollBeltExtent,
          );

  @override
  bool resolveHideHandlesWhileScrolling(BuildContext context) =>
      super.hideHandlesWhileScrolling == null
      ? delegate.resolveHideHandlesWhileScrolling(context)
      : super.resolveHideHandlesWhileScrolling(context);

  @override
  bool resolveHideDraggedHandle(
    BuildContext context, {
    bool editable = false,
  }) => super.hideDraggedHandle == null
      ? delegate.resolveHideDraggedHandle(context, editable: editable)
      : super.resolveHideDraggedHandle(context, editable: editable);

  @override
  bool resolveHideHandleBehindMagnifier(BuildContext context) =>
      super.hideHandleBehindMagnifier == null
      ? delegate.resolveHideHandleBehindMagnifier(context)
      : super.resolveHideHandleBehindMagnifier(context);

  @override
  Duration get magnifierDuration => delegate.magnifierDuration;

  @override
  Duration get magnifierMovementDuration => delegate.magnifierMovementDuration;

  @override
  Curve get magnifierMovementCurve => delegate.magnifierMovementCurve;

  @override
  bool get magnifierTrackHorizontal => delegate.magnifierTrackHorizontal;

  @override
  Duration get toolbarDuration => delegate.toolbarDuration;

  @override
  Duration get toolbarExitDuration => delegate.toolbarExitDuration;

  @override
  ElSelectionHandle? buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double lineHeight,
    Color color,
  ) => handles ? delegate.buildHandle(context, type, lineHeight, color) : null;

  @override
  ElSelectionMagnifier? buildMagnifier(
    BuildContext context,
    MagnifierInfo info, {
    required double animationValue,
  }) => magnifier
      ? delegate.buildMagnifier(context, info, animationValue: animationValue)
      : null;

  @override
  Widget? buildToolbar(
    BuildContext context,
    List<ContextMenuButtonItem> items, {
    required bool isAbove,
  }) =>
      toolbar ? delegate.buildToolbar(context, items, isAbove: isAbove) : null;

  @override
  Widget? buildContextMenu(
    BuildContext context,
    List<ContextMenuButtonItem> items, {
    required bool isAbove,
  }) => contextMenu
      ? delegate.buildContextMenu(context, items, isAbove: isAbove)
      : null;
}
