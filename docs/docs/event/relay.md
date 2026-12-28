# 拖动、滚轮与缩放

## 拖动一张贴纸

按住「拖动我」，在浅黄色区域里上下左右移动。`e.delta` 是这一次移动的距离，把它加到原来的位置上，贴纸就会跟着手指走。

<flutter-preview name="eventDrag" expanded>

::: code-group

```dart [自由移动]
Div(
  style: .new(
    transform: .translate(position.dx, position.dy),
  ),
  event: .new(
    onDragUpdate: (e) {
      setState(() => position += e.delta);
    },
  ),
  child: '拖动我',
)
```

<<< @/../lib/examples/event/drag.dart [完整示例]

:::

</flutter-preview>

上面的完整示例用 `clamp` 限制移动范围，贴纸碰到边缘就停下。

- 拖动画布：用 `onDragUpdate`，两个方向都能动。
- 拖动滑块：用 `onHorizontalDragUpdate`，只看水平方向。
- 调整高度：用 `onVerticalDragUpdate`，只看垂直方向。

同一个 `Event` 可以同时监听水平和垂直拖动，但不能再加自由拖动。起拖距离、设备限制见 [EventConfig](./config#eventconfig)。

鼠标开始拖动后，即使指针经过链接或文本框，光标也不会变，下面的控件不会亮起。松手或取消时，悬停会按指针的当前位置恢复。使用上面的拖动回调不需要手动加锁。

如果用 `onPointerDown`、`onPointerMove` 自己实现拖动，在确认抓住手柄或越过拖动阈值时调用 [`e.lockMouseDrag()`](./details#motioneventdetails)。按下序列结束会自动释放；如果支持按 Esc 提前取消，保存并调用它返回的释放函数。单独调用 `e.eagerGesture()` 只决定谁处理指针，不会锁定光标。

## 里面拖到头，外面接着走

一直向右拖。绿色条到 100 以后，紫色条才开始动。比如绿色条已经到 96，再拖 12，绿色用掉 4，剩下 8 留给紫色。

<flutter-preview name="eventRelay">

::: code-group

```dart [计算拖动距离]
double advance(DragEventDetails e, double value) {
  final dx = e.remainingPrimaryDelta(.horizontal);
  final distance = dx.clamp(-value, 100 - value);

  return value + e.consumePrimaryDelta(.horizontal, distance);
}
```

<<< @/../lib/examples/event/relay.dart [完整示例]

:::

</flutter-preview>

`remainingPrimaryDelta` 读出还可以移动多少，`consumePrimaryDelta` 返回这一层实际用了多少。两层都用 `e.delta` 会把同一段距离算两次。调用 `stopPropagation()` 又会让外层完全收不到这次移动。

### 只想让滑块响应怎么办？ {#claim}
要让选区手柄或滑块独占这次拖动，起拖时调用 `e.eagerGesture()`。只有返回 `true` 时才开始操作，结束和取消时都要清掉标记。

```dart
Event(
  onHorizontalDragStart: (e) {
    active = e.eagerGesture(cancelSelfTap: true);
  },
  onHorizontalDragUpdate: (e) {
    if (active) seekTo(e.localX);
  },
  onHorizontalDragEnd: (_) => active = false,
  onHorizontalDragCancel: (_) => active = false,
)
```

`cancelSelfTap` 避免松手时又触发点击。还想允许双指缩放接手，可以加上 `allowScaleUpgrade: true`。如果希望内层拖到头后外层继续，不要独占。

## 用滚轮调节进度

把鼠标放在浅绿色区域内，向下滚动增加进度，向上滚动减少进度。到 0% 或 100% 时，继续往同一方向滚动，进度条不再占用这段距离。

<flutter-preview name="eventWheel">

::: code-group

```dart [用法]
import 'package:flutter/gestures.dart' show PointerScrollEvent;

Event(
  onPointerSignal: (e) {
    if (e.originalEvent is! PointerScrollEvent) return;

    final dy = e.remainingPrimaryDelta(.vertical);
    final distance = dy.clamp(-offset, 1000 - offset);
    final used = e.consumePrimaryDelta(.vertical, distance);
    if (used != 0) setState(() => offset += used);
  },
)
```

<<< @/../lib/examples/event/wheel.dart [完整示例]

:::

</flutter-preview>

`onPointerSignal` 还会收到其他信号，所以先判断是不是 `PointerScrollEvent`。只拦截通知不会阻止默认滚动；确实处理了滚轮时，才扣掉用过的距离。

## 双指缩放和旋转

在紫色区域内用两根手指捏合、张开或旋转。没有触摸屏时，用下面的按钮也能对比效果。

<flutter-preview name="eventScale">

::: code-group

```dart [双指手势]
Event(
  onScaleStart: (_) {
    startZoom = zoom;
    startAngle = angle;
  },
  onScaleUpdate: (e) {
    setState(() {
      zoom = startZoom * e.scale;
      angle = startAngle + e.rotation;
    });
  },
)
```

<<< @/../lib/examples/event/scale.dart [完整示例]

:::

</flutter-preview>

`e.scale` 从本次缩放开始时算起。例如原来是 120%，手指间距变成原来的 1.5 倍，结果就是 180%。每次都乘起始值，不要乘上一次的计算结果。

`e.rotation` 的单位是弧度。需要读取触控板的原始输入时，用 `onPointerPanZoomStart` 和 `onPointerPanZoomUpdate`。同一笔缩放不要再计算一遍。

[拖动参数](./details#drageventdetails) · [缩放参数](./details#scaleeventdetails) · [触控板参数](./details#panzoomeventdetails)
