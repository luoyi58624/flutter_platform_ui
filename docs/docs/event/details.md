<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 事件详情

```dart
import 'package:core_widgets/cores.dart';
```

回调参数包含哪些信息，取决于动作。点击位置看 [TapEventDetails](#tapeventdetails)，拖动距离看 [DragEventDetails](#drageventdetails)，多指缩放看 [ScaleEventDetails](#scaleeventdetails)。

## EventDetails {#eventdetails}

所有普通事件共享的传播、默认动作及当前宿主的焦点操作。

| 声明 | 说明 |
| --- | --- |
| `EventDetails()` | 供子类初始化。 |
| `Object? get originalEvent` | 触发本次回调的 Flutter 输入，焦点变化等没有对应输入时为空。 |
| `bool get propagationStopped` | 当前阶段是否已停止传播。 |
| `bool get defaultPrevented` | 当前阶段是否已拒绝默认动作。 |
| `bool get hasFocus` | 当前回调所属视图或其后代是否持有焦点。 |
| `bool get hasPrimaryFocus` | 当前回调所属视图自身是否持有主焦点。 |
| `void stopPropagation()` | 停止当前事件向外传播。指针按下时截断整个指针序列，点击和拖拽按下时只截断对应的手势。 移动只截断本次及其派生更新。外层已经开始但收不到正常结束的手势通过取消收尾。 |
| `void preventDefault()` | 拒绝当前阶段的组件默认动作。 |
| `void requestFocus()` | 请求当前回调所属视图的焦点。视图须已有焦点节点，例如已声明 onFocus 样式。 焦点操作仅在同步回调期间有效，实际焦点变化由 Flutter 异步提交。 |
| `void unfocus()` | 释放当前回调所属视图的焦点。 |
| `bool nextFocus()` | 按 Flutter 遍历策略移到下一个焦点，无法移动时返回 false。 |
| `bool previousFocus()` | 按 Flutter 遍历策略移到上一个焦点，无法移动时返回 false。 |

## PositionedEventDetails {#positionedeventdetails}

带位置的事件。局部位置以当前接收节点的内容盒为原点。

继承 `EventDetails` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `PositionedEventDetails({required Offset globalPosition, required Offset localPosition})` | 供子类初始化。 |
| `final Offset globalPosition` | 当前事件的全局位置，单位为逻辑像素。 |
| `Offset localPosition` | 相对于当前接收节点的局部位置；Div 以内容盒为原点。 |
| `double get localX` | 当前局部横坐标。 |
| `double get localY` | 当前局部纵坐标。 |
| `double get globalX` | 当前全局横坐标。 |
| `double get globalY` | 当前全局纵坐标。 |

## GestureDetails {#gesturedetails}

指针与手势的公共输入。键盘激活的点击没有对应的指针。

继承 `PositionedEventDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 GestureDetails 的完整长签名与默认参数
```dart
GestureDetails({
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `GestureDetails(…)` | 供子类初始化。 |
| `final int buttons` | 按键位，点击抬起与完成阶段沿用按下时的值。 |
| `int pointerCount` | 当前触点数量。 |
| `PointerEvent? get pointerEvent` | 对应的原始指针输入，键盘点击和语义点击为空。 |
| `int get pointer` | 指针编号，非指针输入为零。 |
| `Duration get timeStamp` | 原始指针或激活键的时间。 |
| `bool get focusPreserved` | 当前回调或内层是否已要求保留焦点。 |
| `bool eagerGesture({bool cancelSelfTap = false, bool allowScaleUpgrade = false})` | 在当前回调内同步独占指针，成功后才能执行业务副作用。已失权、过期或被重入移除返回 false。 `cancelSelfTap` 取消自身最终点击但保留释放和拖拽，`allowScaleUpgrade` 允许同链缩放后来接管。 |
| `void preserveFocus()` | 指针按下时保留现有焦点。 |

## MotionEventDetails {#motioneventdetails}

可以在嵌套节点之间消费位移的指针和拖拽事件。

继承 `GestureDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 MotionEventDetails 的完整长签名与默认参数
```dart
MotionEventDetails({
  required PointerEvent originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
  Offset delta = Offset.zero,
  Offset localDelta = Offset.zero,
  Offset? remainingDelta,
  Offset? remainingLocalDelta,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `MotionEventDetails(…)` | 供子类初始化。 |
| `final PointerEvent originalEvent` | 触发回调的原始输入。读取指针输入时保留当前命中变换。 |
| `final Offset delta` | 本次全局位移。 |
| `Offset localDelta` | 本次局部位移。 |
| `PointerEvent get pointerEvent` | 对应的指针输入，非指针激活时为空。 |
| `Offset get remainingDelta` | 尚未消费的全局位移。 |
| `Offset get remainingLocalDelta` | 尚未消费的局部位移，随全局余额同步变化。 |
| `VoidCallback? lockMouseDrag()` | 用原始指针自行实现拖动时，在确认抓住手柄或越过阈值后调用。 只对当前鼠标按下序列生效，抬起、取消或卸载时自动释放。若业务提前结束 （例如 Esc），可调用返回的释放函数。标准 Drag 手势已自动处理，无需重复调用。 |
| `double remainingPrimaryDelta(Axis axis)` | 读取指定轴向的剩余位移。 |
| `Offset consumeDelta(Offset requested)` | 只扣除有限、同向且不超过余额的位移，返回本层实际消费量。 |
| `double consumePrimaryDelta(Axis axis, double delta)` | 消费指定轴向的位移，返回实际消费的有符号标量。 |
| `Offset consumeAllDelta()` | 消费并返回全部余额，过期详情不会再改变。 |

## PointerEventDetails {#pointereventdetails}

原始指针事件。滚轮位移取自 `PointerScrollEvent.scrollDelta`。

继承 `MotionEventDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 PointerEventDetails 的完整长签名与默认参数
```dart
PointerEventDetails({
  required PointerEvent originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
  Offset delta = Offset.zero,
  Offset localDelta = Offset.zero,
  Offset? remainingDelta,
  Offset? remainingLocalDelta,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `PointerEventDetails(…)` | 创建 `PointerEventDetails`。 |
| `int get pointer` | 指针编号。 |
| `Duration get timeStamp` | 原始输入的时间戳。 |
| `Offset get localPosition` | 相对于当前接收节点的局部位置；Div 以内容盒为原点。 |
| `Offset get localDelta` | 本笔输入在当前宿主坐标系中的位移。 |
| `Offset get remainingLocalDelta` | 剩余全局位移在局部坐标系中的投影。 |
| `PointerEvent get originalEvent` | 触发回调的原始输入。读取指针输入时保留当前命中变换。 |
| `set localPosition(Offset value)` | 相对于当前接收节点的局部位置；Div 以内容盒为原点。 |
| `set localDelta(Offset value)` | 本笔输入在当前宿主坐标系中的位移。 |

## PanZoomEventDetails {#panzoomeventdetails}

触控板的平移、缩放与旋转更新。

继承 `PointerEventDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 PanZoomEventDetails 的完整长签名与默认参数
```dart
PanZoomEventDetails({
  required PointerPanZoomUpdateEvent originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
  Offset delta = Offset.zero,
  Offset localDelta = Offset.zero,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `PanZoomEventDetails(…)` | 创建 `PanZoomEventDetails`。 |
| `PointerPanZoomUpdateEvent get pointerEvent` | 对应的指针输入，非指针激活时为空。 |
| `double get scale` | 触控板缩放比例。 |
| `double get rotation` | 触控板旋转角度，单位为弧度。 |

## TapEventDetails {#tapeventdetails}

点击、连击及各鼠标按键的按下与抬起。键盘激活也会产生点击。

继承 `GestureDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 TapEventDetails 的完整长签名与默认参数
```dart
TapEventDetails({
  Object? originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
  PointerEvent? downEvent,
  int tapCount = 0,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `TapEventDetails(…)` | 创建 `TapEventDetails`。 |
| `final Object? originalEvent` | 触发回调的原始输入。读取指针输入时保留当前命中变换。 |
| `final PointerEvent? downEvent` | 对应的按下输入。延迟单击保留来源，但不再有权独占指针。 |
| `final int tapCount` | 普通按下与抬起为 0，确认点击和连击回调提供对应次数。 |
| `PointerEvent? get pointerEvent` | 对应的指针输入，非指针激活时为空。 |
| `KeyEvent? get keyEvent` | 触发点击的激活键，指针点击时为空。 |

## LongPressEventDetails {#longpresseventdetails}

长按识别时保留最初的按下位置和指针。

继承 `GestureDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 LongPressEventDetails 的完整长签名与默认参数
```dart
LongPressEventDetails({
  required PointerEvent originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `LongPressEventDetails(…)` | 创建 `LongPressEventDetails`。 |
| `final PointerEvent originalEvent` | 触发回调的原始输入。读取指针输入时保留当前命中变换。 |
| `PointerEvent get pointerEvent` | 对应的指针输入，非指针激活时为空。 |

## DragEventDetails {#drageventdetails}

自由拖拽及轴向拖拽。按下阶段尚未确定轴向，结束阶段提供释放速度。

继承 `MotionEventDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 DragEventDetails 的完整长签名与默认参数
```dart
DragEventDetails({
  required PointerEvent originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
  Offset delta = Offset.zero,
  Offset localDelta = Offset.zero,
  Offset? remainingDelta,
  Offset? remainingLocalDelta,
  Offset dragOffset = Offset.zero,
  Axis? dragAxis,
  AxisDirection? dragDirection,
  Velocity velocity = Velocity.zero,
  double? primaryVelocity,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `DragEventDetails(…)` | 创建 `DragEventDetails`。 |
| `final Offset dragOffset` | 起拖后的累计位移。 |
| `final Axis? dragAxis` | 获胜的轴向，Pan 为 null。 |
| `final AxisDirection? dragDirection` | 拖拽起手方向。 |
| `final Velocity velocity` | 释放速度。 |
| `final double? primaryVelocity` | 轴向拖拽的主轴释放速度。 |
| `double? get dragStartDistance` | **内部协作** · 读取组件为本次拖拽指定的设备容差。 |
| `bool get hasGesturePeers` | **内部协作** · 当前真实路径是否还有其他手势需要保留起手容差。 |
| `bool get hasAncestorDragConsumer` | 本次指针是否仍有兼容当前拖拽轴向、可以接手位移的外层拖拽消费者。 |
| `void setDragStartDistance(double distance)` | 组件在拖拽按下阶段按输入设备确定本次起拖容差，不覆盖显式事件配置。 |

## ScaleEventDetails {#scaleeventdetails}

缩放、旋转手势的位置和位移均以触点焦点为准。

继承 `GestureDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ScaleEventDetails 的完整长签名与默认参数
```dart
ScaleEventDetails({
  required PointerEvent originalEvent,
  required Offset globalPosition,
  required Offset localPosition,
  int buttons = 0,
  int pointerCount = 0,
  Offset delta = Offset.zero,
  Offset localDelta = Offset.zero,
  Velocity velocity = Velocity.zero,
  double scale = 1,
  double rotation = 0,
  double logScaleVelocity = 0,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ScaleEventDetails(…)` | 创建 `ScaleEventDetails`。 |
| `final PointerEvent originalEvent` | 触发回调的原始输入。读取指针输入时保留当前命中变换。 |
| `final Offset delta` | 本次焦点在全局坐标系中的位移。 |
| `final Offset localDelta` | 本笔输入在当前宿主坐标系中的位移。 |
| `final Velocity velocity` | 触点焦点的移动速度。 |
| `final double scale` | 本段缩放比例。 |
| `final double rotation` | 本段旋转角度，单位为弧度。 |
| `final double logScaleVelocity` | 缩放比例的对数速度。 |
| `PointerEvent get pointerEvent` | 对应的指针输入，非指针激活时为空。 |

## KeyEventDetails {#keyeventdetails}

键盘按下、重复与抬起。

继承 `EventDetails` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `KeyEventDetails(KeyEvent originalEvent)` | 创建 `KeyEventDetails`。 |
| `final KeyEvent originalEvent` | 触发回调的原始输入。读取指针输入时保留当前命中变换。 |
| `LogicalKeyboardKey get logicalKey` | 按当前键盘布局解释的逻辑键。 |
| `PhysicalKeyboardKey get physicalKey` | 用于配对按下与释放的物理键。 |
| `String? get character` | 按键对应的字符，无字符时为空。 |
| `Duration get timeStamp` | 原始输入的时间戳。 |
| `KeyEventResult get keyResult` | **内部协作** · 单纯停止渲染链冒泡不阻止 Flutter 默认导航；拒绝默认动作才真正消费按键。 |
| `void deferToPlatform()` | **内部协作** · 让平台输入法继续处理，跳过渲染链和 Flutter 焦点链的其余处理器。 |

## FocusEventDetails {#focuseventdetails}

焦点变化及触发该变化的来源。

继承 `PositionedEventDetails` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 FocusEventDetails 的完整长签名与默认参数
```dart
FocusEventDetails({
  required Offset globalPosition,
  required Offset localPosition,
  required FocusReason focusReason,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `FocusEventDetails(…)` | 创建 `FocusEventDetails`。 |
| `final FocusReason focusReason` | 本次获得或失去焦点的原因。 |
