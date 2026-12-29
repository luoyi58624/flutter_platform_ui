# 拖动、滚轮与缩放

## 自由拖动与边界

把 Drag me 拖到四角，贴纸不会越过边界。

<flutter-preview name="eventDrag" expanded>

::: code-group

```dart [Drag]
Div(
  style: .new(
    transform: .translate(position.dx, position.dy),
  ),
  event: .new(
    onDragUpdate: (e) {
      setState(() => position += e.delta);
    },
  ),
  child: 'Drag me',
)
```

<<< @/../lib/examples/event/drag.dart [Full example]

:::

</flutter-preview>

## 拖动接力

持续向右拖。内层到 100 后，外层只接收剩余位移。

<flutter-preview name="eventRelay">

::: code-group

```dart [Delta]
double advance(DragEventDetails e, double value) {
  final dx = e.remainingPrimaryDelta(.horizontal);
  final distance = dx.clamp(-value, 100 - value);

  return value + e.consumePrimaryDelta(.horizontal, distance);
}
```

<<< @/../lib/examples/event/relay.dart [Full example]

:::

</flutter-preview>

### 让滑块独占拖动 {#claim}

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

## 滚轮调节进度

向下滚增加，向上滚减少。到 0% 或 100% 后，继续同向滚动可交给外层。

<flutter-preview name="eventWheel">

::: code-group

```dart [Usage]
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

<<< @/../lib/examples/event/wheel.dart [Full example]

:::

</flutter-preview>

## 双指缩放和旋转

用两指捏合、张开或旋转。桌面端可用 Zoom、Turn 和 Reset。

<flutter-preview name="eventScale">

::: code-group

```dart [Pinch]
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

<<< @/../lib/examples/event/scale.dart [Full example]

:::

</flutter-preview>

[拖动 Switch](../core_widgets/base_widgets/switch#drag) · [缩放多页画布](../core_widgets/base_widgets/preview)
