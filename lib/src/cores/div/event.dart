import 'package:el_flutter/utils.dart' show ElFocusReason;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:el_annotation/el_annotation.dart'
    show $absent, $ElGenUtil, ElFieldGenerator, ElMergeModel, ElModelGenerator;

import 'event/shape.dart';

part 'event.g.dart';

/// 事件回调签名。
typedef ElEventHandler = void Function(ElEventDetails event);

/// 取消只通知已参与的节点，不提供传播和手势控制。
typedef ElCancelEventHandler = void Function(ElEventInfo event);

/// ElEvent 的可选交互配置；null 逐字段回退全局配置及内置默认值。
@ElModelGenerator.copy()
class const ElEventConfig({
  /// 双击、三击中相邻两次点击的最大间隔，默认 300ms。
  final Duration? doubleTapInterval,

  /// 注册双击时是否忽略单击的判定延迟，默认 false。
  ///
  /// 只控制当前节点的 onTap 等待，不影响祖先、后代或其它事件。
  /// 为 true 时自身不等待连击判定，双击、三击仍正常识别。
  final bool? ignoreDoubleTapDelay,

  /// 长按识别等待时间，默认 500ms。未指定时，祖先也接收内层已识别的长按冒泡。
  final Duration? longPressDelay,

  /// 允许识别长按的输入设备。null 沿用全局配置，默认允许全部设备，空集合禁用长按。
  /// 按下时按设备筛选，仅影响长按，保留同一节点的普通点击。
  final Set<PointerDeviceKind>? longPressDevices,

  /// 长按识别前允许偏离按下位置的最大距离，单位为逻辑像素，默认使用 Flutter 的 kTouchSlop。
  /// 超出后只取消长按，普通点击的移动范围仍由 [tapCancelDistance] 决定。
  final double? longPressCancelDistance,

  /// 点击取消距离，默认 null：主键移出节点取消、移回恢复，侧键按 10 个逻辑像素取消。
  final double? tapCancelDistance,

  /// 触摸按压反馈的延迟，默认 Duration.zero；滚动列表中可避免划过时闪烁。
  final Duration? delayTouchDown,

  /// 按压反馈的最短保持时间，默认 100ms，快速轻点也能看到反馈。
  final Duration? delayTouchUp,

  /// 同一按键重复事件的最小间隔，默认 100ms；Duration.zero 表示不限流。
  final Duration? keyRepeatInterval,

  /// 起拖距离，默认 null，使用设备及拖拽轴向对应的默认容差。
  final double? dragStartDistance,

  /// 允许拖拽和缩放的设备，默认 null，表示全部设备。
  final Set<PointerDeviceKind>? dragDevices,
}) with _$ElEventConfig;

/// ElView 声明的事件回调，等值比较使用回调空性。
@ElModelGenerator.copy(generateEquality: false)
class const ElEvent({
  /// 实例交互配置；未设置的字段在使用时读取 [defaultConfig]。
  @ElFieldGenerator(useMerge: true) final ElEventConfig? config,

  /// 事件宿主的命中行为，默认覆盖布局盒。
  final HitTestBehavior behavior = HitTestBehavior.opaque,

  /// 基础光标；null 表示未声明，ElView 生效的样式光标优先。
  final MouseCursor? cursor,

  /// 指针进入回调。
  final ElEventHandler? onPointerEnter,

  /// 指针悬停回调。
  final ElEventHandler? onPointerHover,

  /// 指针离开回调。
  final ElEventHandler? onPointerExit,

  /// 指针按下回调。
  final ElEventHandler? onPointerDown,

  /// 指针移动回调。
  final ElEventHandler? onPointerMove,

  /// 指针抬起回调。
  final ElEventHandler? onPointerUp,

  /// 指针取消回调。
  final ElCancelEventHandler? onPointerCancel,

  /// 触控板平移缩放开始回调。
  final ElEventHandler? onPointerPanZoomStart,

  /// 触控板平移缩放更新回调。
  final ElEventHandler? onPointerPanZoomUpdate,

  /// 触控板平移缩放结束回调。
  final ElEventHandler? onPointerPanZoomEnd,

  /// 鼠标滚轮或其他指针信号回调。
  final ElEventHandler? onPointerSignal,

  /// 主键点击候选或主焦点的激活键按下回调。
  final ElEventHandler? onTapDown,

  /// 主键点击候选收到配对释放，或激活键抬起。最终点击由 [onTap] 确认。
  final ElEventHandler? onTapUp,

  /// 点击回调。
  final ElEventHandler? onTap,

  /// 连击计数达到二时回调。
  final ElEventHandler? onDoubleTap,

  /// 连击第二次按下时回调。
  final ElEventHandler? onDoubleTapDown,

  /// 连击计数达到三时回调。
  final ElEventHandler? onTripleTap,

  /// 连击第三次按下时回调。
  final ElEventHandler? onTripleTapDown,

  /// 第二按钮按下回调，通常对应鼠标右键。
  final ElEventHandler? onSecondaryTapDown,

  /// 第二按钮抬起回调。
  final ElEventHandler? onSecondaryTapUp,

  /// 第二按钮点击回调。
  final ElEventHandler? onSecondaryTap,

  /// 第三按钮按下回调，通常对应鼠标中键。
  final ElEventHandler? onTertiaryTapDown,

  /// 第三按钮抬起回调。
  final ElEventHandler? onTertiaryTapUp,

  /// 第三按钮点击回调。
  final ElEventHandler? onTertiaryTap,

  /// 前进按钮按下回调。
  final ElEventHandler? onForwardTapDown,

  /// 前进按钮抬起回调。
  final ElEventHandler? onForwardTapUp,

  /// 前进按钮点击回调。
  final ElEventHandler? onForwardTap,

  /// 后退按钮按下回调。
  final ElEventHandler? onBackTapDown,

  /// 后退按钮抬起回调。
  final ElEventHandler? onBackTapUp,

  /// 后退按钮点击回调。
  final ElEventHandler? onBackTap,

  /// 主键按住达到配置时间时回调。嵌套监听按延迟先后竞争，延迟相同时从内向外冒泡。
  final ElEventHandler? onLongPress,

  /// 主键点击候选或激活键取消时的回调。
  final ElCancelEventHandler? onTapCancel,

  /// 拖拽候选按下时回调，停止传播后外层不再参与本次拖拽。
  final ElEventHandler? onDragDown,

  /// 自由拖拽开始回调。
  final ElEventHandler? onDragStart,

  /// 自由拖拽更新回调。
  final ElEventHandler? onDragUpdate,

  /// 自由拖拽结束回调。
  final ElEventHandler? onDragEnd,

  /// 已开始的自由拖拽取消时回调。
  final ElCancelEventHandler? onDragCancel,

  /// 垂直拖拽开始回调。
  final ElEventHandler? onVerticalDragStart,

  /// 垂直拖拽更新回调。
  final ElEventHandler? onVerticalDragUpdate,

  /// 垂直拖拽结束回调。
  final ElEventHandler? onVerticalDragEnd,

  /// 垂直拖拽取消回调。
  final ElCancelEventHandler? onVerticalDragCancel,

  /// 水平拖拽开始回调（对应官方 `onHorizontalDragStart`）。
  final ElEventHandler? onHorizontalDragStart,

  /// 水平拖拽更新回调。
  final ElEventHandler? onHorizontalDragUpdate,

  /// 水平拖拽结束回调。
  final ElEventHandler? onHorizontalDragEnd,

  /// 水平拖拽取消回调。
  final ElCancelEventHandler? onHorizontalDragCancel,

  /// 缩放开始回调；未声明拖拽时，单指平移也按缩放派发。
  final ElEventHandler? onScaleStart,

  /// 缩放更新回调。
  final ElEventHandler? onScaleUpdate,

  /// 缩放结束回调，增减触点会结束当前段并开始新段。
  final ElEventHandler? onScaleEnd,

  /// 缩放取消回调。
  final ElCancelEventHandler? onScaleCancel,

  /// 旋转更新回调。
  final ElEventHandler? onRotationUpdate,

  /// 键盘按下回调。
  final ElEventHandler? onKeyDown,

  /// 键盘重复按下回调。
  final ElEventHandler? onKeyRepeat,

  /// 键盘抬起回调。
  final ElEventHandler? onKeyUp,

  /// 获得焦点回调。
  final ElEventHandler? onFocus,

  /// 失去焦点回调。
  final ElEventHandler? onBlur,
}) with _$ElEvent {
  this
    : assert(
        (onDragStart == null && onDragUpdate == null && onDragEnd == null && onDragCancel == null) ||
            (onVerticalDragStart == null &&
                onVerticalDragUpdate == null &&
                onVerticalDragEnd == null &&
                onVerticalDragCancel == null &&
                onHorizontalDragStart == null &&
                onHorizontalDragUpdate == null &&
                onHorizontalDragEnd == null &&
                onHorizontalDragCancel == null),
        '自由拖拽（onDrag*）与轴向拖拽（onVerticalDrag* / onHorizontalDrag*）互斥。',
      );

  /// 是否包含点击语义相关回调。
  bool get hasTapLikeCallback =>
      onTap != null ||
      onTapDown != null ||
      onTapUp != null ||
      onDoubleTap != null ||
      onDoubleTapDown != null ||
      onTripleTap != null ||
      onTripleTapDown != null ||
      onLongPress != null;

  /// 是否包含键盘回调。
  bool get hasKeyboardCallback => onKeyDown != null || onKeyRepeat != null || onKeyUp != null;

  /// 是否声明了业务回调。
  bool get hasAnyCallback => shape.isNotEmpty;

  /// 是否声明了拖拽回调。
  bool get hasDragCallback => shape.drag;

  /// 是否声明了缩放回调。
  bool get hasScaleCallback =>
      onScaleStart != null ||
      onScaleUpdate != null ||
      onScaleEnd != null ||
      onScaleCancel != null ||
      onRotationUpdate != null;

  static final _shapeCache = Expando<EventShape>('ElEvent shape');

  /// 全局默认交互配置；实例 config 的非 null 字段优先。
  ///
  /// 修改后在下一次配置读取时生效，不需要重建 ElEvent。
  static ElEventConfig defaultConfig = const ElEventConfig();

  /// 已声明回调的位图；普通不可变声明弱缓存复用，子类保留实时回调查询。
  @internal
  EventShape get shape =>
      runtimeType == ElEvent ? (_shapeCache[this] ??= EventShape.compile(this)) : EventShape.compile(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    // 只换闭包不改变相等性，回调只比较声明了哪些。
    return other is ElEvent &&
        behavior == other.behavior &&
        cursor == other.cursor &&
        config == other.config &&
        shape == other.shape;
  }

  @override
  int get hashCode => Object.hash(behavior, cursor, config, shape);
}

/// 当前输入和宿主坐标。取消回调和普通回调共用记录函数时，可用此类型接收参数。
sealed class ElEventInfo({
  /// Flutter 原始指针或键盘事件。
  final Object? originalEvent,

  /// 当前全局位置。
  required final Offset globalPosition,

  /// 当前接收节点的局部位置。
  required var Offset localPosition,

  /// 本次全局位移。
  final Offset delta = Offset.zero,

  /// 本次局部位移。
  var Offset localDelta = Offset.zero,

  /// 尚未消费的全局位移。
  Offset? remainingDelta,

  /// 尚未消费的局部位移。
  Offset? remainingLocalDelta,

  /// 起拖后的累计位移。
  final Offset dragOffset = Offset.zero,

  /// 获胜的轴向，Pan 为 null。
  final Axis? dragAxis,

  /// 拖拽起手方向。
  final AxisDirection? dragDirection,

  /// 释放速度。
  final Velocity velocity = Velocity.zero,

  /// 轴向拖拽的主轴释放速度。
  final double? primaryVelocity,

  /// 当前触点数量。
  var int pointerCount = 0,

  /// 指针按键位。
  final int buttons = 0,

  /// 连击计数。
  final int tapCount = 0,

  /// 本段缩放比例。
  final double scale = 1,

  /// 本段旋转角度，单位为弧度。
  final double rotation = 0,

  /// 缩放比例的对数速度。
  final double logScaleVelocity = 0,

  /// 焦点变化来源。
  final ElFocusReason? focusReason,
}) {
  /// 尚未消费的全局位移。
  Offset remainingDelta = remainingDelta ?? delta;

  /// 尚未消费的局部位移。
  Offset remainingLocalDelta = remainingLocalDelta ?? localDelta;

  /// 对应的原始指针输入。
  PointerEvent? get pointerEvent => originalEvent is PointerEvent ? originalEvent as PointerEvent : null;

  /// 指针编号，非指针输入为零。
  int get pointer => pointerEvent?.pointer ?? 0;

  /// 原始指针时间。
  Duration get timeStamp => pointerEvent?.timeStamp ?? Duration.zero;

  /// 当前按键的逻辑键。
  LogicalKeyboardKey? get logicalKey => originalEvent is KeyEvent ? (originalEvent as KeyEvent).logicalKey : null;

  /// 当前按键的物理键。
  PhysicalKeyboardKey? get physicalKey => originalEvent is KeyEvent ? (originalEvent as KeyEvent).physicalKey : null;

  /// 当前按键产生的字符。
  String? get character => originalEvent is KeyEvent ? (originalEvent as KeyEvent).character : null;

  /// 当前局部横坐标。
  double get localX => localPosition.dx;

  /// 当前局部纵坐标。
  double get localY => localPosition.dy;

  /// 当前全局横坐标。
  double get globalX => globalPosition.dx;

  /// 当前全局纵坐标。
  double get globalY => globalPosition.dy;

  /// 读取指定轴向的剩余位移。
  double remainingPrimaryDelta(Axis axis) => axis == .horizontal ? remainingDelta.dx : remainingDelta.dy;
}

/// 普通事件在输入信息之外提供传播和手势控制。
class ElEventDetails extends ElEventInfo {
  ElEventDetails({
    super.originalEvent,
    required super.globalPosition,
    required super.localPosition,
    super.delta,
    super.localDelta,
    super.remainingDelta,
    super.remainingLocalDelta,
    super.dragOffset,
    super.dragAxis,
    super.dragDirection,
    super.velocity,
    super.primaryVelocity,
    super.pointerCount,
    super.buttons,
    super.tapCount,
    super.scale,
    super.rotation,
    super.logScaleVelocity,
    super.focusReason,
  });

  bool _stopped = false, _prevented = false, _focusPreserved = false, _keyboardTapMatched = false;
  Offset Function(Offset)? _toLocalDelta;
  double? _dragStartDistance;
  static void Function(ElEventDetails, bool, bool)? _eagerResolver;
  static bool Function(ElEventDetails)? _ancestorDragResolver;
  Object? _eagerOwner;
  PointerEvent? _eagerDown;

  /// 当前节点是否记录了匹配的按下事件。Escape 按下时表示有待取消的空格按压。
  /// 按键冒泡到祖先时不携带这份记录。
  bool get keyboardTapMatched => _keyboardTapMatched;

  /// 当前阶段是否已停止传播。
  bool get propagationStopped => _stopped;

  /// 当前阶段是否已拒绝默认动作。
  bool get defaultPrevented => _prevented;

  /// 本次指针是否仍有兼容当前拖拽轴向、可以接手位移的外层拖拽消费者。
  bool get hasAncestorDragConsumer => _ancestorDragResolver?.call(this) ?? false;

  /// 停止当前事件向外传播。指针按下时截断整个指针序列，点击和拖拽按下时只截断对应的手势。
  ///
  /// 移动只截断本次及其派生更新。外层已经开始但收不到正常结束的手势通过取消收尾。
  /// 取消通知只提供 [ElEventInfo]，即使把参数转回 [ElEventDetails] 也不能截断取消。
  void stopPropagation() => _stopped = true;

  /// 认领本次指针，已胜出时同步取消其他成员；按下阶段的未决请求等待竞技场裁决。
  ///
  /// [cancelSelfTap] 取消自身最终点击但保留释放和拖拽，[allowScaleUpgrade] 允许同链缩放后来接管。
  void eagerGesture({bool cancelSelfTap = false, bool allowScaleUpgrade = false}) =>
      _eagerResolver?.call(this, cancelSelfTap, allowScaleUpgrade);

  /// 拒绝当前阶段的组件默认动作。
  void preventDefault() => _prevented = true;

  /// 指针按下时保留现有焦点。
  void preserveFocus() => _focusPreserved = true;

  /// 消费同方向的位移，最多消耗当前余量，外层收到剩余部分。
  void consumeDelta(Offset requested) {
    final consumed = Offset(_consumed(remainingDelta.dx, requested.dx), _consumed(remainingDelta.dy, requested.dy));
    if (consumed == Offset.zero) return;
    remainingDelta -= consumed;
    remainingLocalDelta = _toLocalDelta?.call(remainingDelta) ?? remainingDelta;
  }

  static double _consumed(double remaining, double requested) =>
      requested.sign == remaining.sign ? requested.clamp(-remaining.abs(), remaining.abs()) : 0;

  /// 消费指定轴向的位移。
  void consumePrimaryDelta(Axis axis, double delta) =>
      consumeDelta(axis == .horizontal ? Offset(delta, 0) : Offset(0, delta));

  /// 消费全部剩余位移。
  void consumeAllDelta() => remainingDelta = remainingLocalDelta = Offset.zero;
}

/// 供包内宿主读取焦点保留、键盘按压和局部位移换算。
extension EventDetailsAccess on ElEventDetails {
  /// 共用静态认领入口，事件详情只保存宿主与按下身份，不逐次创建回调闭包。
  static void installEagerResolver(void Function(ElEventDetails, bool, bool) resolver) =>
      ElEventDetails._eagerResolver ??= resolver;

  /// 共用当前路线的祖先拖拽查询，不为事件详情额外绑定闭包。
  static void installAncestorDragResolver(bool Function(ElEventDetails) resolver) =>
      ElEventDetails._ancestorDragResolver ??= resolver;

  Object? get eagerOwner => _eagerOwner;
  PointerEvent? get eagerDown => _eagerDown;

  void bindEagerSource(Object owner, PointerEvent down) {
    _eagerOwner = owner;
    _eagerDown = down;
  }

  bool get focusPreserved => _focusPreserved;
  void setKeyboardTapMatched(bool value) => _keyboardTapMatched = value;
  void resolveLocalDelta(Offset Function(Offset) resolver) => _toLocalDelta = resolver;

  /// 读取组件为本次拖拽指定的设备容差，不覆盖显式事件配置。
  double? get dragStartDistance => _dragStartDistance;

  /// 组件在拖拽按下阶段按输入设备确定本次起拖容差。
  void setDragStartDistance(double distance) {
    assert(distance.isFinite && distance >= 0);
    _dragStartDistance = distance;
  }
}
