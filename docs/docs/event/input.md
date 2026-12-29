# 点击、长按与键盘

## 单击、双击和长按

点一下、快速点两下，再长按半秒，对比三组计数和最后收到的事件。

<flutter-preview name="eventTap" expanded>

::: code-group

```dart [Counters]
Event(
  onTap: (_) => setState(() => taps++),
  onDoubleTap: (_) => setState(() => doubles++),
  onLongPress: (_) => setState(() => holds++),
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
Event(
  onPointerEnter: (e) => setState(() => point = e.localPosition),
  onPointerHover: (e) => setState(() => point = e.localPosition),
  onPointerExit: (_) => setState(() => point = null),
)
```

<<< @/../lib/examples/event/hover.dart [Full example]

:::

</flutter-preview>

## 阻止点击冒泡 {#bubble}

分别点 Bubble 和 Stop，对比 Inner、Outer 两个计数。

<flutter-preview name="eventPropagation">

::: code-group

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
Event(
  config: const .new(keyboardActivation: .button),
  onTap: (e) => add(e.keyEvent == null ? 'Click' : 'Key'),
)
```

<<< @/../lib/examples/event/keyboard.dart [Full example]

:::

</flutter-preview>

[试试原始 Button 的键盘激活](../core_widgets/base_widgets/button)
