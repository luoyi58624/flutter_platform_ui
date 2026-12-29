# 点击、长按与键盘

## 单击、双击和长按

点一下、快速点两下，再长按半秒，对比三组计数和最后收到的事件。

<flutter-preview name="eventTap" expanded>

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final taps = useState(0);
    final doubles = useState(0);
    final holds = useState(0);
    return Div(
      event: .new(
        onTap: (_) => taps.value++,
        onDoubleTap: (_) => doubles.value++,
        onLongPress: (_) => holds.value++,
      ),
      child: 'Tap ${taps.value} / Two ${doubles.value} / Hold ${holds.value}',
    );
  },
)
```

<<< @/../lib/examples/event/tap.dart [Full example]

:::

</flutter-preview>

### 长按一秒，单击不等双击

```dart
Event(
  config: const .new(
    longPressDelay: .new(seconds: 1),
    ignoreDoubleTapDelay: true,
  ),
  onTap: (_) => showTools(),
  onDoubleTap: (_) => zoomIn(),
  onLongPress: (e) => showMenuAt(e.globalPosition),
)
```

### 列表里的按压反馈 {#press}

在可拖动的 [Scroll](../scroll/) 里，触屏滑动会取消按压，快速轻点会在松手时短暂高亮。确认操作用 `onTap`。

## 跟着鼠标显示位置

移入蓝色区域，移动后再移出。触屏上可以直接点一下。

<flutter-preview name="eventHover">

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final point = useState<Offset?>(null);
    return Div(
      style: const .new(width: 260, height: 120),
      event: .new(
        onPointerEnter: (e) => point.value = e.localPosition,
        onPointerHover: (e) => point.value = e.localPosition,
        onPointerExit: (_) => point.value = null,
      ),
      child: point.value?.toString() ?? 'Hover here',
    );
  },
)
```

<<< @/../lib/examples/event/hover.dart [Full example]

:::

</flutter-preview>

## 阻止点击冒泡 {#bubble}

分别点 Bubble 和 Stop，对比 Inner、Outer 两个计数。

<flutter-preview name="eventPropagation">

::: code-group

<<< @/../lib/examples/event/propagation.dart#usage [Usage]

```dart [Favorite]
Div(
  event: .new(onTap: (_) => openCard()),
  child: StopPropagation(
    child: Div(
      event: .new(onTap: (_) => toggleFavorite()),
      child: 'Star',
    ),
  ),
)
```

<<< @/../lib/examples/event/propagation.dart#implementation [Implementation]

<<< @/../lib/examples/event/propagation.dart [Full example]

:::

</flutter-preview>

### 仅在编辑时拦截

```dart
Event(
  onTapDown: (e) {
    if (editing) e.stopPropagation();
  },
  onTap: (_) => toggleFavorite(),
)
```

## 回车与空格 {#keyboard}

用 Tab 聚焦按钮。按下回车或松开空格，观察触发方式和次数。

<flutter-preview name="eventKeyboard">

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final count = useState(0);
    return Div(
      event: .new(
        config: const .new(keyboardActivation: .button),
        onTap: (_) => count.value++,
      ),
      child: 'Add one: ${count.value}',
    );
  },
)
```

<<< @/../lib/examples/event/keyboard.dart [Full example]

:::

</flutter-preview>

[试试原始 Button 的键盘激活](../core_widgets/base_widgets/button)
