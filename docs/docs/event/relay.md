# 拖动、滚轮与缩放

## 自由拖动与边界

把 Drag me 拖到四角，贴纸不会越过边界。

<flutter-preview name="eventDrag" expanded>

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final position = useState<Offset>(.zero);
    return Div(
      style: .new(
        transform: .translate(position.value.dx, position.value.dy),
      ),
      event: .new(onDragUpdate: (e) => position.value += e.delta),
      child: 'Drag me',
    );
  },
)
```

<<< @/../lib/examples/event/drag.dart [Full example]

:::

</flutter-preview>

## 拖动接力

持续向右拖。内层到 100 后，外层只接收剩余位移。

<flutter-preview name="eventRelay">

::: code-group

<<< @/../lib/examples/event/relay.dart#usage [Usage]

<<< @/../lib/examples/event/relay.dart#delta [Drag delta]

<<< @/../lib/examples/event/relay.dart#implementation [Implementation]

<<< @/../lib/examples/event/relay.dart [Full example]

:::

</flutter-preview>

### 让滑块独占拖动 {#claim}

```dart
final active = useRef(false);
final event = Event(
  onHorizontalDragStart: (e) {
    active.value = e.eagerGesture(cancelSelfTap: true);
  },
  onHorizontalDragUpdate: (e) {
    if (active.value) seekTo(e.localX);
  },
  onHorizontalDragEnd: (_) => active.value = false,
  onHorizontalDragCancel: (_) => active.value = false,
);
```

## 滚轮调节进度

向下滚增加，向上滚减少。到 0% 或 100% 后，继续同向滚动可交给外层。

<flutter-preview name="eventWheel">

::: code-group

```dart [Usage]
import 'package:flutter/gestures.dart' show PointerScrollEvent;

HookBuilder(
  builder: (_) {
    final offset = useState(500.0);
    return Div(
      event: .new(
        onPointerSignal: (e) {
          if (e.originalEvent is! PointerScrollEvent) return;
          final dy = e.remainingPrimaryDelta(.vertical);
          final distance = dy.clamp(-offset.value, 1000 - offset.value);
          offset.value += e.consumePrimaryDelta(.vertical, distance);
        },
      ),
      child: '${(offset.value / 10).round()}%',
    );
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

```dart [Usage]
HookBuilder(
  builder: (_) {
    final zoom = useState(1.0);
    final angle = useState(0.0);
    final startZoom = useRef(1.0);
    final startAngle = useRef(0.0);
    return Div(
      event: .new(
        onScaleStart: (_) {
          startZoom.value = zoom.value;
          startAngle.value = angle.value;
        },
        onScaleUpdate: (e) {
          zoom.value = startZoom.value * e.scale;
          angle.value = startAngle.value + e.rotation;
        },
      ),
      style: .new(transform: .scale(zoom.value)),
      child: Div(
        style: .new(transform: .rotate(angle.value)),
        child: 'Zoom',
      ),
    );
  },
)
```

<<< @/../lib/examples/event/scale.dart#controls [Controls]

<<< @/../lib/examples/event/scale.dart#implementation [Implementation]

<<< @/../lib/examples/event/scale.dart [Full example]

:::

</flutter-preview>

[拖动 Switch](../core_widgets/base_widgets/switch#drag) · [缩放多页画布](../core_widgets/base_widgets/preview)
