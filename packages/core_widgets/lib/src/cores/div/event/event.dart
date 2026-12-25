import 'package:el_annotation/el_annotation.dart'
    show $absent, $ElGenUtil, ElFieldGenerator, ElMergeModel, ElModelGenerator;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerPanZoomUpdateEvent, PointerScrollEvent;
import 'package:flutter/services.dart';

import '../../../../flutter_widgets.dart';
import '../../../foundation/focus/reason.dart';
import 'shape.dart';

export '../../../foundation/focus/reason.dart' show FocusReason;

part 'event.g.dart';
part 'details.dart';

/// 普通事件按回调类别提供具体的详情类型。
typedef EventHandler<T extends EventDetails> = void Function(T event);

/// 拖拽与缩放取消时传递导致取消的 Flutter 原始指针输入。
typedef CancelEventHandler = void Function(PointerEvent event);

/// 主焦点视图将哪些按键转换为按压反馈和点击。长按重复不产生额外点击。
enum KeyboardActivation {
  /// 只派发原始按键，不模拟点击。
  none,

  /// Enter 或小键盘 Enter 首次按下时点击。
  enter,

  /// 空格按下后，在同一视图松开时点击。
  space,

  /// 同时支持 [enter] 和 [space]。
  button,
}

/// Event 的可选交互配置；null 逐字段回退全局配置及内置默认值。
@ElModelGenerator.copy()
class const EventConfig({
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

  /// 键盘激活策略，默认 [KeyboardActivation.none]。不影响原始按键回调。
  final KeyboardActivation? keyboardActivation,

  /// 同一按键 [Event.onKeyRepeat] 的最小间隔，默认 100ms；Duration.zero 表示不限流。
  final Duration? keyRepeatInterval,

  /// 起拖距离，默认 null，使用设备及拖拽轴向对应的默认容差。
  final double? dragStartDistance,

  /// 允许拖拽和缩放的设备，默认 null，表示全部设备。
  final Set<PointerDeviceKind>? dragDevices,
}) with _$EventConfig;

/// Div 声明的事件回调，等值比较使用回调空性。
@ElModelGenerator.copy(generateEquality: false)
class const Event({
  /// 实例交互配置；未设置的字段在使用时读取 [defaultConfig]。
  @ElFieldGenerator(useMerge: true) final EventConfig? config,

  /// 事件宿主的命中行为，默认覆盖布局盒。
  final HitTestBehavior behavior = HitTestBehavior.opaque,

  /// 基础光标；null 表示未声明，Div 生效的样式光标优先。
  final MouseCursor? cursor,

  /// 指针进入回调。
  final EventHandler<PointerEventDetails>? onPointerEnter,

  /// 指针悬停回调。
  final EventHandler<PointerEventDetails>? onPointerHover,

  /// 指针离开回调。
  final EventHandler<PointerEventDetails>? onPointerExit,

  /// 指针按下回调。
  final EventHandler<PointerEventDetails>? onPointerDown,

  /// 指针移动回调。
  final EventHandler<PointerEventDetails>? onPointerMove,

  /// 指针抬起回调。
  final EventHandler<PointerEventDetails>? onPointerUp,

  /// 指针取消，包括宿主退出指针路线时合成的 Flutter 取消事件。
  final ValueChanged<PointerCancelEvent>? onPointerCancel,

  /// 触控板平移缩放开始回调。
  final EventHandler<PointerEventDetails>? onPointerPanZoomStart,

  /// 触控板平移缩放更新回调。
  final EventHandler<PanZoomEventDetails>? onPointerPanZoomUpdate,

  /// 触控板平移缩放结束回调。
  final EventHandler<PointerEventDetails>? onPointerPanZoomEnd,

  /// 鼠标滚轮或其他指针信号回调。
  final EventHandler<PointerEventDetails>? onPointerSignal,

  /// 主键点击候选或主焦点的激活键按下回调。
  final EventHandler<TapEventDetails>? onTapDown,

  /// 主键点击候选收到配对释放，或激活键抬起。最终点击由 [onTap] 确认。
  final EventHandler<TapEventDetails>? onTapUp,

  /// 主键点击或 [EventConfig.keyboardActivation] 指定的键盘激活。
  /// 在按键冒泡时调用 [EventDetails.preventDefault] 可取消默认点击。
  final EventHandler<TapEventDetails>? onTap,

  /// 连击计数达到二时回调。
  final EventHandler<TapEventDetails>? onDoubleTap,

  /// 连击第二次按下时回调。
  final EventHandler<TapEventDetails>? onDoubleTapDown,

  /// 连击计数达到三时回调。
  final EventHandler<TapEventDetails>? onTripleTap,

  /// 连击第三次按下时回调。
  final EventHandler<TapEventDetails>? onTripleTapDown,

  /// 第二按钮按下回调，通常对应鼠标右键。
  final EventHandler<TapEventDetails>? onSecondaryTapDown,

  /// 第二按钮抬起回调。
  final EventHandler<TapEventDetails>? onSecondaryTapUp,

  /// 第二按钮点击回调。
  final EventHandler<TapEventDetails>? onSecondaryTap,

  /// 第三按钮按下回调，通常对应鼠标中键。
  final EventHandler<TapEventDetails>? onTertiaryTapDown,

  /// 第三按钮抬起回调。
  final EventHandler<TapEventDetails>? onTertiaryTapUp,

  /// 第三按钮点击回调。
  final EventHandler<TapEventDetails>? onTertiaryTap,

  /// 前进按钮按下回调。
  final EventHandler<TapEventDetails>? onForwardTapDown,

  /// 前进按钮抬起回调。
  final EventHandler<TapEventDetails>? onForwardTapUp,

  /// 前进按钮点击回调。
  final EventHandler<TapEventDetails>? onForwardTap,

  /// 后退按钮按下回调。
  final EventHandler<TapEventDetails>? onBackTapDown,

  /// 后退按钮抬起回调。
  final EventHandler<TapEventDetails>? onBackTapUp,

  /// 后退按钮点击回调。
  final EventHandler<TapEventDetails>? onBackTap,

  /// 主键按住达到配置时间时回调。嵌套监听按延迟先后竞争，延迟相同时从内向外冒泡。
  final EventHandler<LongPressEventDetails>? onLongPress,

  /// 点击取消时传入触发取消的原始指针事件，键盘激活取消时传入 null。
  final ValueChanged<PointerEvent?>? onTapCancel,

  /// 拖拽候选按下时回调，停止传播后外层不再参与本次拖拽。
  final EventHandler<DragEventDetails>? onDragDown,

  /// 自由拖拽开始回调。
  final EventHandler<DragEventDetails>? onDragStart,

  /// 自由拖拽更新回调。
  final EventHandler<DragEventDetails>? onDragUpdate,

  /// 自由拖拽结束回调。
  final EventHandler<DragEventDetails>? onDragEnd,

  /// 已开始的自由拖拽取消时回调。
  final CancelEventHandler? onDragCancel,

  /// 垂直拖拽开始回调。
  final EventHandler<DragEventDetails>? onVerticalDragStart,

  /// 垂直拖拽更新回调。
  final EventHandler<DragEventDetails>? onVerticalDragUpdate,

  /// 垂直拖拽结束回调。
  final EventHandler<DragEventDetails>? onVerticalDragEnd,

  /// 垂直拖拽取消回调。
  final CancelEventHandler? onVerticalDragCancel,

  /// 水平拖拽开始回调（对应官方 `onHorizontalDragStart`）。
  final EventHandler<DragEventDetails>? onHorizontalDragStart,

  /// 水平拖拽更新回调。
  final EventHandler<DragEventDetails>? onHorizontalDragUpdate,

  /// 水平拖拽结束回调。
  final EventHandler<DragEventDetails>? onHorizontalDragEnd,

  /// 水平拖拽取消回调。
  final CancelEventHandler? onHorizontalDragCancel,

  /// 缩放开始回调；未声明拖拽时，单指平移也按缩放派发。
  final EventHandler<ScaleEventDetails>? onScaleStart,

  /// 缩放更新回调。
  final EventHandler<ScaleEventDetails>? onScaleUpdate,

  /// 缩放结束回调，增减触点会结束当前段并开始新段。
  final EventHandler<ScaleEventDetails>? onScaleEnd,

  /// 缩放取消回调。
  final CancelEventHandler? onScaleCancel,

  /// 旋转更新回调。
  final EventHandler<ScaleEventDetails>? onRotationUpdate,

  /// 键盘首次按下回调。长按重复请单独声明 [onKeyRepeat]。
  final EventHandler<KeyEventDetails>? onKeyDown,

  /// 键盘重复按下回调，按 [EventConfig.keyRepeatInterval] 限流。
  final EventHandler<KeyEventDetails>? onKeyRepeat,

  /// 键盘抬起回调。
  final EventHandler<KeyEventDetails>? onKeyUp,

  /// 获得焦点回调。
  final EventHandler<FocusEventDetails>? onFocus,

  /// 失去焦点回调。
  final EventHandler<FocusEventDetails>? onBlur,
}) with _$Event {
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

  /// 焦点管理与按键派发共用的有效激活策略。
  @internal
  KeyboardActivation get keyboardActivation =>
      config?.keyboardActivation ?? defaultConfig.keyboardActivation ?? KeyboardActivation.none;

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

  static final _shapeCache = Expando<EventShape>('Event shape');

  /// 全局默认交互配置；实例 config 的非 null 字段优先。
  ///
  /// 修改后在下一次配置读取时生效，不需要重建 Event。
  static EventConfig defaultConfig = const EventConfig();

  /// 已声明回调的位图；普通不可变声明弱缓存复用，子类保留实时回调查询。
  @internal
  EventShape get shape =>
      runtimeType == Event ? (_shapeCache[this] ??= EventShape.compile(this)) : EventShape.compile(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    // 只换闭包不改变相等性，回调只比较声明了哪些。
    return other is Event &&
        behavior == other.behavior &&
        cursor == other.cursor &&
        config == other.config &&
        shape == other.shape;
  }

  @override
  int get hashCode => Object.hash(behavior, cursor, config, shape);
}
