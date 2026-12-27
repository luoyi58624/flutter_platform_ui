<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 引擎配置与回调

```dart
import 'package:core_widgets/event.dart';
import 'package:core_widgets/cores.dart';
```

传给 [EventEngin](./engine) 或 Div 的声明。`Event` 的参数按输入阶段列出；[详情类型](./details) 决定回调里可执行的操作。生成的 `copyWith` 中 `$absent` 表示省略，显式传 `null` 可清除可空字段。详见[输入与传播](./input)。

## Event {#event}

视图的事件声明。等值比较只区分回调是否存在，不比较闭包身份。

::: details 展开 Event 的完整长签名与默认参数
```dart
const Event({
  EventConfig? config,
  HitTestBehavior behavior = HitTestBehavior.opaque,
  MouseCursor? cursor,
  EventHandler<PointerEventDetails>? onPointerEnter,
  EventHandler<PointerEventDetails>? onPointerHover,
  EventHandler<PointerEventDetails>? onPointerExit,
  EventHandler<PointerEventDetails>? onPointerDown,
  EventHandler<PointerEventDetails>? onPointerMove,
  EventHandler<PointerEventDetails>? onPointerUp,
  ValueChanged<PointerCancelEvent>? onPointerCancel,
  EventHandler<PointerEventDetails>? onPointerPanZoomStart,
  EventHandler<PanZoomEventDetails>? onPointerPanZoomUpdate,
  EventHandler<PointerEventDetails>? onPointerPanZoomEnd,
  EventHandler<PointerEventDetails>? onPointerSignal,
  EventHandler<TapEventDetails>? onTapDown,
  EventHandler<TapEventDetails>? onTapUp,
  EventHandler<TapEventDetails>? onTap,
  EventHandler<TapEventDetails>? onDoubleTap,
  EventHandler<TapEventDetails>? onDoubleTapDown,
  EventHandler<TapEventDetails>? onTripleTap,
  EventHandler<TapEventDetails>? onTripleTapDown,
  EventHandler<TapEventDetails>? onSecondaryTapDown,
  EventHandler<TapEventDetails>? onSecondaryTapUp,
  EventHandler<TapEventDetails>? onSecondaryTap,
  EventHandler<TapEventDetails>? onTertiaryTapDown,
  EventHandler<TapEventDetails>? onTertiaryTapUp,
  EventHandler<TapEventDetails>? onTertiaryTap,
  EventHandler<TapEventDetails>? onForwardTapDown,
  EventHandler<TapEventDetails>? onForwardTapUp,
  EventHandler<TapEventDetails>? onForwardTap,
  EventHandler<TapEventDetails>? onBackTapDown,
  EventHandler<TapEventDetails>? onBackTapUp,
  EventHandler<TapEventDetails>? onBackTap,
  EventHandler<LongPressEventDetails>? onLongPress,
  ValueChanged<PointerEvent?>? onTapCancel,
  EventHandler<DragEventDetails>? onDragDown,
  EventHandler<DragEventDetails>? onDragStart,
  EventHandler<DragEventDetails>? onDragUpdate,
  EventHandler<DragEventDetails>? onDragEnd,
  CancelEventHandler? onDragCancel,
  EventHandler<DragEventDetails>? onVerticalDragStart,
  EventHandler<DragEventDetails>? onVerticalDragUpdate,
  EventHandler<DragEventDetails>? onVerticalDragEnd,
  CancelEventHandler? onVerticalDragCancel,
  EventHandler<DragEventDetails>? onHorizontalDragStart,
  EventHandler<DragEventDetails>? onHorizontalDragUpdate,
  EventHandler<DragEventDetails>? onHorizontalDragEnd,
  CancelEventHandler? onHorizontalDragCancel,
  EventHandler<ScaleEventDetails>? onScaleStart,
  EventHandler<ScaleEventDetails>? onScaleUpdate,
  EventHandler<ScaleEventDetails>? onScaleEnd,
  CancelEventHandler? onScaleCancel,
  EventHandler<ScaleEventDetails>? onRotationUpdate,
  EventHandler<KeyEventDetails>? onKeyDown,
  EventHandler<KeyEventDetails>? onKeyRepeat,
  EventHandler<KeyEventDetails>? onKeyUp,
  EventHandler<FocusEventDetails>? onFocus,
  EventHandler<FocusEventDetails>? onBlur,
})

Event copyWith({
  Object? config = $absent,
  Object? behavior = $absent,
  Object? cursor = $absent,
  Object? onPointerEnter = $absent,
  Object? onPointerHover = $absent,
  Object? onPointerExit = $absent,
  Object? onPointerDown = $absent,
  Object? onPointerMove = $absent,
  Object? onPointerUp = $absent,
  Object? onPointerCancel = $absent,
  Object? onPointerPanZoomStart = $absent,
  Object? onPointerPanZoomUpdate = $absent,
  Object? onPointerPanZoomEnd = $absent,
  Object? onPointerSignal = $absent,
  Object? onTapDown = $absent,
  Object? onTapUp = $absent,
  Object? onTap = $absent,
  Object? onDoubleTap = $absent,
  Object? onDoubleTapDown = $absent,
  Object? onTripleTap = $absent,
  Object? onTripleTapDown = $absent,
  Object? onSecondaryTapDown = $absent,
  Object? onSecondaryTapUp = $absent,
  Object? onSecondaryTap = $absent,
  Object? onTertiaryTapDown = $absent,
  Object? onTertiaryTapUp = $absent,
  Object? onTertiaryTap = $absent,
  Object? onForwardTapDown = $absent,
  Object? onForwardTapUp = $absent,
  Object? onForwardTap = $absent,
  Object? onBackTapDown = $absent,
  Object? onBackTapUp = $absent,
  Object? onBackTap = $absent,
  Object? onLongPress = $absent,
  Object? onTapCancel = $absent,
  Object? onDragDown = $absent,
  Object? onDragStart = $absent,
  Object? onDragUpdate = $absent,
  Object? onDragEnd = $absent,
  Object? onDragCancel = $absent,
  Object? onVerticalDragStart = $absent,
  Object? onVerticalDragUpdate = $absent,
  Object? onVerticalDragEnd = $absent,
  Object? onVerticalDragCancel = $absent,
  Object? onHorizontalDragStart = $absent,
  Object? onHorizontalDragUpdate = $absent,
  Object? onHorizontalDragEnd = $absent,
  Object? onHorizontalDragCancel = $absent,
  Object? onScaleStart = $absent,
  Object? onScaleUpdate = $absent,
  Object? onScaleEnd = $absent,
  Object? onScaleCancel = $absent,
  Object? onRotationUpdate = $absent,
  Object? onKeyDown = $absent,
  Object? onKeyRepeat = $absent,
  Object? onKeyUp = $absent,
  Object? onFocus = $absent,
  Object? onBlur = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Event(…)` | 创建 `Event`。 |
| `final EventConfig? config` | 实例交互配置；未设置的字段在使用时读取 `defaultConfig`。 |
| `final HitTestBehavior behavior` | 事件宿主的命中行为，默认覆盖布局盒。 |
| `final MouseCursor? cursor` | 基础光标；null 表示未声明，Div 生效的样式光标优先。 |

### 指针、滚轮与触控板

| 声明 | 说明 |
| --- | --- |
| `onPointerEnter` | 指针进入回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerHover` | 指针悬停回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerExit` | 指针离开回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerDown` | 指针按下回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerMove` | 指针移动回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerUp` | 指针抬起回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerCancel` | 指针取消，包括宿主退出指针路线时合成的 Flutter 取消事件。<br>`final ValueChanged<PointerCancelEvent>?` |
| `onPointerPanZoomStart` | 触控板平移缩放开始回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerPanZoomUpdate` | 触控板平移缩放更新回调。<br>`final EventHandler<PanZoomEventDetails>?` |
| `onPointerPanZoomEnd` | 触控板平移缩放结束回调。<br>`final EventHandler<PointerEventDetails>?` |
| `onPointerSignal` | 鼠标滚轮或其他指针信号回调。<br>`final EventHandler<PointerEventDetails>?` |

### 点击、连击与长按

| 声明 | 说明 |
| --- | --- |
| `onTapDown` | 主键点击候选或主焦点的激活键按下回调。<br>`final EventHandler<TapEventDetails>?` |
| `onTapUp` | 主键点击候选收到配对释放，或激活键抬起。最终点击由 `onTap` 确认。<br>`final EventHandler<TapEventDetails>?` |
| `onTap` | 主键点击或 `EventConfig.keyboardActivation` 指定的键盘激活。 在按键冒泡时调用 `EventDetails.preventDefault` 可取消默认点击。<br>`final EventHandler<TapEventDetails>?` |
| `onDoubleTap` | 连击计数达到二时回调。<br>`final EventHandler<TapEventDetails>?` |
| `onDoubleTapDown` | 连击第二次按下时回调。<br>`final EventHandler<TapEventDetails>?` |
| `onTripleTap` | 连击计数达到三时回调。<br>`final EventHandler<TapEventDetails>?` |
| `onTripleTapDown` | 连击第三次按下时回调。<br>`final EventHandler<TapEventDetails>?` |
| `onSecondaryTapDown` | 第二按钮按下回调，通常对应鼠标右键。<br>`final EventHandler<TapEventDetails>?` |
| `onSecondaryTapUp` | 第二按钮抬起回调。<br>`final EventHandler<TapEventDetails>?` |
| `onSecondaryTap` | 第二按钮点击回调。<br>`final EventHandler<TapEventDetails>?` |
| `onTertiaryTapDown` | 第三按钮按下回调，通常对应鼠标中键。<br>`final EventHandler<TapEventDetails>?` |
| `onTertiaryTapUp` | 第三按钮抬起回调。<br>`final EventHandler<TapEventDetails>?` |
| `onTertiaryTap` | 第三按钮点击回调。<br>`final EventHandler<TapEventDetails>?` |
| `onForwardTapDown` | 前进按钮按下回调。<br>`final EventHandler<TapEventDetails>?` |
| `onForwardTapUp` | 前进按钮抬起回调。<br>`final EventHandler<TapEventDetails>?` |
| `onForwardTap` | 前进按钮点击回调。<br>`final EventHandler<TapEventDetails>?` |
| `onBackTapDown` | 后退按钮按下回调。<br>`final EventHandler<TapEventDetails>?` |
| `onBackTapUp` | 后退按钮抬起回调。<br>`final EventHandler<TapEventDetails>?` |
| `onBackTap` | 后退按钮点击回调。<br>`final EventHandler<TapEventDetails>?` |
| `onLongPress` | 主键按住达到配置时间时回调。嵌套监听按延迟先后竞争，延迟相同时从内向外冒泡。<br>`final EventHandler<LongPressEventDetails>?` |
| `onTapCancel` | 点击取消时传入触发取消的原始指针事件，键盘激活取消时传入 null。<br>`final ValueChanged<PointerEvent?>?` |

### 自由与轴向拖拽

| 声明 | 说明 |
| --- | --- |
| `onDragDown` | 拖拽候选按下时回调，停止传播后外层不再参与本次拖拽。<br>`final EventHandler<DragEventDetails>?` |
| `onDragStart` | 自由拖拽开始回调。<br>`final EventHandler<DragEventDetails>?` |
| `onDragUpdate` | 自由拖拽更新回调。<br>`final EventHandler<DragEventDetails>?` |
| `onDragEnd` | 自由拖拽结束回调。<br>`final EventHandler<DragEventDetails>?` |
| `onDragCancel` | 已开始的自由拖拽取消时回调。<br>`final CancelEventHandler?` |
| `onVerticalDragStart` | 垂直拖拽开始回调。<br>`final EventHandler<DragEventDetails>?` |
| `onVerticalDragUpdate` | 垂直拖拽更新回调。<br>`final EventHandler<DragEventDetails>?` |
| `onVerticalDragEnd` | 垂直拖拽结束回调。<br>`final EventHandler<DragEventDetails>?` |
| `onVerticalDragCancel` | 垂直拖拽取消回调。<br>`final CancelEventHandler?` |
| `onHorizontalDragStart` | 水平拖拽开始回调（对应官方 `onHorizontalDragStart`）。<br>`final EventHandler<DragEventDetails>?` |
| `onHorizontalDragUpdate` | 水平拖拽更新回调。<br>`final EventHandler<DragEventDetails>?` |
| `onHorizontalDragEnd` | 水平拖拽结束回调。<br>`final EventHandler<DragEventDetails>?` |
| `onHorizontalDragCancel` | 水平拖拽取消回调。<br>`final CancelEventHandler?` |

### 缩放与旋转

| 声明 | 说明 |
| --- | --- |
| `onScaleStart` | 缩放开始回调；未声明拖拽时，单指平移也按缩放派发。<br>`final EventHandler<ScaleEventDetails>?` |
| `onScaleUpdate` | 缩放更新回调。<br>`final EventHandler<ScaleEventDetails>?` |
| `onScaleEnd` | 缩放结束回调，增减触点会结束当前段并开始新段。<br>`final EventHandler<ScaleEventDetails>?` |
| `onScaleCancel` | 缩放取消回调。<br>`final CancelEventHandler?` |
| `onRotationUpdate` | 旋转更新回调。<br>`final EventHandler<ScaleEventDetails>?` |

### 键盘与焦点

| 声明 | 说明 |
| --- | --- |
| `onKeyDown` | 键盘首次按下回调。长按重复请单独声明 `onKeyRepeat`。<br>`final EventHandler<KeyEventDetails>?` |
| `onKeyRepeat` | 键盘重复按下回调，按 `EventConfig.keyRepeatInterval` 限流。<br>`final EventHandler<KeyEventDetails>?` |
| `onKeyUp` | 键盘抬起回调。<br>`final EventHandler<KeyEventDetails>?` |
| `onFocus` | 获得焦点回调。<br>`final EventHandler<FocusEventDetails>?` |
| `onBlur` | 失去焦点回调。<br>`final EventHandler<FocusEventDetails>?` |

### 默认配置、能力判断与复制

| 声明 | 说明 |
| --- | --- |
| `static EventConfig defaultConfig` | 全局默认交互配置；实例 config 的非 null 字段优先。 修改后在下一次配置读取时生效，不需要重建 Event。 |
| `bool get hasTapLikeCallback` | 是否包含点击语义相关回调。 |
| `KeyboardActivation get keyboardActivation` | **内部协作** · 焦点管理与按键派发共用的有效激活策略。 |
| `bool get hasAnyCallback` | 是否声明了业务回调。 |
| `bool get hasDragCallback` | 是否声明了拖拽回调。 |
| `bool get hasScaleCallback` | 是否声明了缩放回调。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较配置、命中行为、光标和回调是否存在；替换闭包不改变等值结果。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |
| `Event merge(Event? other)` | 逐字段合并 config；行为取对方的值，光标和回调使用对方非空值。 |

## EventConfig {#eventconfig}

Event 的可选交互配置；null 逐字段回退全局配置及内置默认值。

::: details 展开 EventConfig 的完整长签名与默认参数
```dart
const EventConfig({
  Duration? doubleTapInterval,
  bool? ignoreDoubleTapDelay,
  Duration? longPressDelay,
  Set<PointerDeviceKind>? longPressDevices,
  double? longPressCancelDistance,
  double? tapCancelDistance,
  Duration? delayTouchDown,
  Duration? delayTouchUp,
  KeyboardActivation? keyboardActivation,
  Duration? keyRepeatInterval,
  double? dragStartDistance,
  Set<PointerDeviceKind>? dragDevices,
})

EventConfig copyWith({
  Object? doubleTapInterval = $absent,
  Object? ignoreDoubleTapDelay = $absent,
  Object? longPressDelay = $absent,
  Object? longPressDevices = $absent,
  Object? longPressCancelDistance = $absent,
  Object? tapCancelDistance = $absent,
  Object? delayTouchDown = $absent,
  Object? delayTouchUp = $absent,
  Object? keyboardActivation = $absent,
  Object? keyRepeatInterval = $absent,
  Object? dragStartDistance = $absent,
  Object? dragDevices = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `EventConfig(…)` | 创建 `EventConfig`。 |
| `final Duration? doubleTapInterval` | 双击、三击中相邻两次点击的最大间隔，默认 300ms。 |
| `final bool? ignoreDoubleTapDelay` | 注册双击时是否忽略单击的判定延迟，默认 false。 只控制当前节点的 onTap 等待，不影响祖先、后代或其它事件。 为 true 时自身不等待连击判定，双击、三击仍正常识别。 |
| `final Duration? longPressDelay` | 长按识别等待时间，默认 500ms。未指定时，祖先也接收内层已识别的长按冒泡。 |
| `final Set<PointerDeviceKind>? longPressDevices` | 允许识别长按的输入设备。null 沿用全局配置，默认允许全部设备，空集合禁用长按。 按下时按设备筛选，仅影响长按，保留同一节点的普通点击。 |
| `final double? longPressCancelDistance` | 长按识别前允许偏离按下位置的最大距离，单位为逻辑像素，默认使用 Flutter 的 kTouchSlop。 超出后只取消长按，普通点击的移动范围仍由 `tapCancelDistance` 决定。 |
| `final double? tapCancelDistance` | 点击取消距离，默认 null：主键移出节点取消、移回恢复，侧键按 10 个逻辑像素取消。 |
| `final Duration? delayTouchDown` | 触摸按压反馈的延迟，默认 Duration.zero；滚动列表中可避免划过时闪烁。 |
| `final Duration? delayTouchUp` | 按压反馈的最短保持时间，默认 100ms，快速轻点也能看到反馈。 |
| `final KeyboardActivation? keyboardActivation` | 键盘激活策略，默认 `KeyboardActivation.none`。不影响原始按键回调。 |
| `final Duration? keyRepeatInterval` | 同一按键 `Event.onKeyRepeat` 的最小间隔，默认 100ms；Duration.zero 表示不限流。 |
| `final double? dragStartDistance` | 起拖距离，默认 null，使用设备及拖拽轴向对应的默认容差。 |
| `final Set<PointerDeviceKind>? dragDevices` | 允许拖拽和缩放的设备，默认 null，表示全部设备。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |
| `EventConfig merge(EventConfig? other)` | 合并另一份声明，优先使用对方已声明的值。 |

## KeyboardActivation {#keyboardactivation}

主焦点视图将哪些按键转换为按压反馈和点击。长按重复不产生额外点击。

| 声明 | 说明 |
| --- | --- |
| `static const KeyboardActivation none` | 只派发原始按键，不模拟点击。 |
| `static const KeyboardActivation enter` | Enter 或小键盘 Enter 首次按下时点击。 |
| `static const KeyboardActivation space` | 空格按下后，在同一视图松开时点击。 |
| `static const KeyboardActivation button` | 同时支持 `enter` 和 `space`。 |
| `static const List<KeyboardActivation> values` | 按声明顺序列出全部枚举值。 |

## EventHandler {#eventhandler}

普通事件按回调类别提供具体的详情类型。

`typedef EventHandler<T extends EventDetails> = void Function(T event)`

## CancelEventHandler {#canceleventhandler}

拖拽与缩放取消时传递导致取消的 Flutter 原始指针输入。

`typedef CancelEventHandler = void Function(PointerEvent event)`

## StopPropagation {#stoppropagation}

在 onTapDown 中阻止子树的主键点击向外冒泡，保留拖拽、悬停与键盘事件。 例如在可点击的卡片中包裹收藏按钮，点击按钮时不触发整卡操作。

继承 `Div` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const StopPropagation({Key? key, required Widget child})` | 创建 `StopPropagation`。 |
| `static bool pointerDown(PointerDownEvent event)` | 原生控件接管按下事件时，阻止外层 Div 登记手势并保留焦点。 此次按下已被其他控件拦截时返回 false。 |
