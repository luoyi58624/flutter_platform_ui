# 点击与状态

## 点击签到

点一次，数字加一。`Event.onTap` 负责响应点击，显示数字的 `Div` 直接监听 `count`。

<flutter-preview name="divLive" expanded>

::: code-group

```dart [用法]
// 放在 State 里
final count = ValueNotifier<int>(0);

@override
Widget build(BuildContext context) => Div(
  event: .new(onTap: (_) => count.value++),
  child: count,
);

@override
void dispose() {
  count.dispose();
  super.dispose();
}
```

<<< @/../lib/examples/div/live.dart [完整示例]

:::

</flutter-preview>

`child: count` 会跟着数字更新。写成 `child: count.value` 则只会显示这次构建时的值。要把「点击签到」和数字并排显示，可以像完整示例那样，用 `Row` 放两个 `Div`。

## 按住和松开有什么区别？ {#选中和按压}

按住「关注更新」，按钮变淡。松手后，文字变成「已关注」，绿色背景保留下来。再点一次取消关注。

<flutter-preview name="divChoice">

::: code-group

```dart [用法]
Div(
  selected: following,
  style: const .new(
    onTap: .new(opacity: 0.7),
    onSelected: .new(
      bgColor: .new(0xff087568),
      color: .new(0xffffffff),
    ),
  ),
  event: .new(onTap: (_) => setState(() => following = !following)),
  child: following ? '已关注' : '关注更新',
)
```

<<< @/../lib/examples/div/choice.dart [完整示例]

:::

</flutter-preview>

- `Style.onTap`：短暂的按压反馈。在[可滚动列表](../event/input#press)里，手指起滑不会立即点亮按钮，快速轻点会在松手时短暂显示。
- `Event.onTap`：确认点击后执行，这里用它改变 `following`。
- `Style.onSelected`：只要 `selected` 为 `true` 就生效。

## 禁用按钮

先往购物袋里加两件商品，再点「禁用」。按钮变灰，继续点也不会增加数量。恢复后，之前的两件还在。

<flutter-preview name="divDisabled">

::: code-group

```dart [用法]
Div(
  disabled: soldOut,
  style: const .new(
    onDisabled: .new(
      bgColor: .new(0xffe1e5ea),
      color: .new(0xff637083),
    ),
  ),
  event: .new(onTap: (_) => setState(() => count++)),
  child: '加入购物袋  ·  $count',
)
```

<<< @/../lib/examples/div/disabled.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

只改颜色仍然可以点击。`disabled: true` 才会阻止点击和聚焦，也会取消子组件正在进行的操作。

## 让装饰层穿透点击

遮在按钮上方的色块不该挡住点击。用 Flutter 的 `IgnorePointer` 包住色块，不要禁用按钮。`core_widgets/flutter_widgets.dart` 已导出该组件。

```dart
Stack(
  children: [
    button,
    const Positioned.fill(
      child: IgnorePointer(
        child: Div(style: .new(bgColor: .new(0x22000000))),
      ),
    ),
  ],
)
```

用 `IgnorePointer(ignoring: isClosing, child: panel)` 可以让退场中的面板穿透。它不改变布局和绘制，整个子树都不能接收新的指针命中。若装饰上还有可点击的按钮，把按钮放在同一个 `Stack` 中，作为穿透层之外的兄弟节点。键盘焦点另用 `ExcludeFocus` 控制。

`Div` 和 `Stack` 只在自己的盒内测试子项。`Clip.none` 允许画出边界，不会让越界部分可点。比如面板接缝不占布局空间，但要有 4px 的拖动热区，可以把透明 `Div` 放进两个面板共用的 `Stack`，盖住接缝两侧各 2px。

[让按钮支持键盘操作](../event/input#keyboard) · [设置按钮的读屏提示](./usage#semantics)
