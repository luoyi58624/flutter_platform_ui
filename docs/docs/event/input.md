# 点击、长按与键盘

## 单击、双击和长按

点一下紫色区域，再快速点两下。最后按住半秒不松手，看看哪一项加了 1。

<flutter-preview name="eventTap" expanded>

::: code-group

```dart [分别计数]
Event(
  onTap: (_) => setState(() => taps++),
  onDoubleTap: (_) => setState(() => doubles++),
  onLongPress: (_) => setState(() => holds++),
)
```

<<< @/../lib/examples/event/tap.dart [完整示例]

:::

</flutter-preview>

**为什么单击要等一下？** 同时监听双击时，第一次松手后还不能确定用户会不会再点。默认等 300 毫秒。只注册 `onTap` 就不用等。

::: details 想改成长按一秒，或让单击立即响应？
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

`ignoreDoubleTapDelay: true` 不会取消双击。想让「打开」和「放大」只执行一个，就保留默认值。

只调整当前组件时传 `Event.config`，统一修改应用里的默认值用 `Event.defaultConfig`。单个设置优先使用组件自己的值。[查看时间、距离和设备设置](./config#eventconfig)
:::

### 保存操作写在哪？

用 `onTap`。按下后，用户可能改成拖动，或者移到按钮外再松手。`onTapUp` 只能说明松开了，不代表要保存。

| 动作 | 回调 |
| --- | --- |
| 按下按钮 | `onTapDown` |
| 松开按钮 | `onTapUp` |
| 确认点击 | `onTap` |
| 取消点击 | `onTapCancel` |
| 鼠标右键、中键 | `onSecondaryTap`、`onTertiaryTap` |

### 列表里的按钮什么时候变色？ {#press}

照常写 `Style.onTap` 和 `Event.onTap`，不需要给每个按钮设置延时。手指按在可以拖动的 [Scroll](../scroll/) 里时，`onPointerDown`、`onTapDown` 照常送达，长按也从这时开始计时。只有按压样式先等等：

- **接着滑动**：滚动接管后取消按压，不会在松手时补亮。
- **按住不动**：满 100 毫秒显示按压样式，随后松手或转为滚动就恢复。
- **快速轻点**：确认点击时立刻显示按压样式，从松手起保留 64 毫秒。不需要等反馈结束才执行点击。

列表不能拖动时，触摸和普通按钮一样立即显示反馈。鼠标、笔和键盘不等滚动判定。自定义渲染时用 `EventEngin.pressVisible` 绘制按压样式，不要用 `pressed` 代替。

## 跟着鼠标显示位置

把鼠标移进蓝色区域，不需要按住。移动时圆点跟着走，离开时消失。触屏上可以直接点一下。

<flutter-preview name="eventHover">

::: code-group

```dart [用法]
Event(
  onPointerEnter: (e) => setState(() => point = e.localPosition),
  onPointerHover: (e) => setState(() => point = e.localPosition),
  onPointerExit: (_) => setState(() => point = null),
)
```

<<< @/../lib/examples/event/hover.dart [完整示例]

:::

</flutter-preview>

## 点收藏时，不要同时打开卡片 {#bubble}

按钮放在可点击的卡片里，点一次，按钮和卡片都可能收到点击。先点「允许冒泡」，再点「只改内层」，对比上面的两个数字。

<flutter-preview name="eventPropagation">

::: code-group

```dart [收藏按钮]
Div(
  event: .new(onTap: (_) => openCard()),
  child: StopPropagation(
    child: Div(
      event: .new(onTap: (_) => toggleFavorite()),
      child: '收藏',
    ),
  ),
)
```

<<< @/../lib/examples/event/propagation.dart [完整示例]

:::

</flutter-preview>

用 `StopPropagation` 包住按钮即可。它只拦下主键点击，不会挡住外层的拖动或键盘操作。

::: details 只想在编辑时拦住外层点击？
```dart
Event(
  onTapDown: (e) {
    if (editing) e.stopPropagation();
  },
  onTap: (_) => toggleFavorite(),
)
```

在 `onTapDown` 里阻止点击往外传。如果连后续拖动也不能交给外层，改在 `onPointerDown` 里拦截。只想保留输入框焦点，用 `e.preserveFocus()`。
:::

## 回车和空格也能点按钮 {#keyboard}

点一下按钮，出现橙色边框后按回车或空格。也可以按 Tab 移到按钮。数字会继续增加，前面的文字变成「键盘」。

<flutter-preview name="eventKeyboard">

::: code-group

```dart [用法]
Event(
  config: const .new(keyboardActivation: .button),
  onTap: (e) => add(e.keyEvent == null ? '点击' : '键盘'),
)
```

<<< @/../lib/examples/event/keyboard.dart [完整示例]

:::

</flutter-preview>

`.button` 支持两种键：回车按下时触发，空格松开时触发。只要其中一种，改用 `.enter` 或 `.space`。默认的 `.none` 不会把按键当成点击。

想自己处理快捷键，用 `onKeyDown`、`onKeyRepeat` 和 `onKeyUp`。如果已经处理了回车，调用 `e.preventDefault()` 可以避免再触发一次点击。

[全部回调](./config#event) · [焦点与按键参数](./details#keyeventdetails)
