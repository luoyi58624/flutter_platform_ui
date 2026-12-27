# 位移接力与多指

嵌套组件通常不需要抢指针。比如横向滑块已靠近右端，手指继续右移 12 个逻辑像素，滑块只剩 4 个像素可走：内层消费 4，外层拿到余下 8。两层都使用原始 `delta` 就会重复移动，两层都停止传播则会丢失余量。

## 试试同一笔移动

在灰色区域向右拖。内层先从 0 走到 100，然后外层继续。反向拖动时仍然按内到外依次消费。数字是本层累计使用的逻辑像素，不是手指的绝对位置。

<flutter-preview name="eventRelay">

<<< @/../lib/examples/event.dart#relay

</flutter-preview>

### 读余额，再消费

1. `delta` 是本笔全局位移，`localDelta` 是当前盒子的局部位移。二者都不代表剩余量。
2. 通过 `remainingDelta`、`remainingLocalDelta` 或 `remainingPrimaryDelta(axis)` 读取余额。用组件自身的边界算出期望用量。
3. `consumePrimaryDelta(axis, amount)` 或 `consumeDelta(offset)` 只扣有限、同向、不超过余额的分量。用**返回的实际值**更新业务，另一轴不会因为本层锁轴自动清空。
4. 确实处理了整笔输入才调用 `consumeAllDelta()`。回调返回后详情可用来记录数据，但不能再改变此次派发；不要先 `await` 再消费。

例如还剩 `(8, -3)` 时请求 `(12, 2)`，只能使用 `(8, 0)`，余额 `(0, -3)`。外层依然能滚动。`stopPropagation()` 是截断通知，不能作为消费量的替代。

## 起拖与换指

`onDragDown` 是自由和轴向拖拽共用的候选阶段，此时轴向还未确定。接下来选择一类监听：

| 方式 | 回调 | 适合 |
| --- | --- | --- |
| 自由 | `onDragStart / Update / End / Cancel` | 二维平移、画布 |
| 水平 | `onHorizontalDragStart / Update / End / Cancel` | 滑块、横向分页 |
| 垂直 | `onVerticalDragStart / Update / End / Cancel` | 纵向滚动、调整高度 |

水平和垂直可在同一声明中同时监听。**自由拖拽的四个阶段与轴向拖拽互斥**，不能把自由的 Start 与水平的 Update 混用。`dragDevices` 限制拖拽和缩放设备；`dragStartDistance` 显式指定起拖距离。也可在 `onDragDown` 内调用 `setDragStartDistance` 提供本次设备的非负有限容差，优先级低于显式配置。

`dragAxis` 在自由拖拽时为空；`dragDirection` 是起手方向。`dragOffset` 是起拖后的累计位移，不要把它当每帧增量。释放读取 `velocity`，单轴场景可用 `primaryVelocity`。快速轻扫可能在松手时补发拖拽，不能假定每次都经历多个 Update。`hasAncestorDragConsumer` 可判断当前路线是否还有兼容的上层消费者。

一根驱动指抬起时，同一宿主上仍合格的触点可以接手。引擎保留轴、累计位移和唯一一次 Start，重设位置和测速基线；最后一根合格触点离开才结束。这与上一节的**同一笔位移在多个宿主间接力**是两件事。

## 什么时候独占 {#claim}

```dart
Event(
  onHorizontalDragStart: (e) {
    if (!e.eagerGesture(cancelSelfTap: true, allowScaleUpgrade: true)) return;
    beginScrub(e.localX);
  },
  onHorizontalDragUpdate: (e) => scrubTo(e.localX),
  onHorizontalDragEnd: (e) => finishScrub(),
  onHorizontalDragCancel: (input) => cancelScrub(),
);
```

选区手柄、需要排他的滑块才考虑 `eagerGesture`。它只在仍有资格的同步回调中成功，悬停、滚轮信号、过期详情和已失权的输入不能认领。失败时不要做依赖独占的副作用；如果后续回调也要求独占，应记录成功状态并在 End / Cancel 清除。

`cancelSelfTap` 默认 `false`；设为 `true` 会取消自身最终点击，保留释放与拖动。`allowScaleUpgrade` 默认 `false`；设为 `true` 允许同链缩放后续接管。普通接力无需独占，否则上层可能已被取消，没法继续用余额。

## 缩放、旋转与触控板

- 多指几何用 `onScaleStart`、`onScaleUpdate`、`onScaleEnd`、`onScaleCancel`。`globalPosition` / `localPosition` 是触点焦点，`delta` / `localDelta` 是焦点平移。`ScaleEventDetails` 不继承可消费位移的 `MotionEventDetails`。
- `scale` 是本段相对比例，不是上一帧增量。用段起始值乘比例，不要逐帧连乘。`rotation` 用弧度，`onRotationUpdate` 和缩放更新各自控制传播。触点集合变化要留意基线重设；旋转穿过 ±π 时按连续角差跟踪。
- 结束时可读取焦点 `velocity` 和对数缩放速度 `logScaleVelocity`。取消时接收的是原始指针输入，不要用取消当作正常释放来启动惯性。
- 触控板的原始平移缩放序列是 `onPointerPanZoomStart`、`onPointerPanZoomUpdate`、`onPointerPanZoomEnd`。更新给出 `PanZoomEventDetails`，可读取 `scale`、`rotation` 和可消费位移；不要再把同一操作当作滚轮重复处理。

## 鼠标滚轮与平台默认动作

```dart
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widgets.dart' show Axis;

Event(
  onPointerSignal: (e) {
    if (e.originalEvent is! PointerScrollEvent) return;
    final dy = e.remainingPrimaryDelta(Axis.vertical);
    final request = dy.clamp(-offset, maxOffset - offset);
    final used = e.consumePrimaryDelta(Axis.vertical, request);
    if (used != 0) scrollTo(offset + used);
  },
);
```

这里 `offset` 是当前滚动位置，范围为 `0..maxOffset`。滚轮的位移取自 `PointerScrollEvent.scrollDelta`。如果已到底而输入仍向下，消费 0，外层就能接力。`stopPropagation()` 只停止传播；实际消费或明确 `preventDefault()` 才会使引擎拒绝平台默认动作。独立根统一应答平台信号，业务回调不要再手动应答。
