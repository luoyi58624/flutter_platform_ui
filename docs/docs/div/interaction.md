# 点击与状态

## 点击签到

点一次，数字加一。`Event.onTap` 负责响应点击，显示数字的 `Div` 直接监听 `count`。

<flutter-preview name="divLive">

::: code-group

```dart [用法]
// 放在 State 里
final count = ValueNotifier<int>(0);

@override
Widget build(BuildContext context) => Div(
  event: Event(onTap: (_) => count.value++),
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
  style: const Style(
    onTap: Style(opacity: 0.7),
    onSelected: Style(
      bgColor: Color(0xff087568),
      color: Color(0xffffffff),
    ),
  ),
  event: Event(onTap: (_) => setState(() => following = !following)),
  child: following ? '已关注' : '关注更新',
)
```

<<< @/../lib/examples/div/choice.dart [完整示例]

:::

</flutter-preview>

- `Style.onTap`：按住时的样式，松手就恢复。
- `Event.onTap`：确认点击后执行，这里用它改变 `following`。
- `Style.onSelected`：只要 `selected` 为 `true` 就生效。

## 禁用按钮

先往购物袋里加两件商品，再点「禁用」。按钮变灰，继续点也不会增加数量。恢复后，之前的两件还在。

<flutter-preview name="divDisabled">

::: code-group

```dart [用法]
Div(
  disabled: soldOut,
  style: const Style(
    onDisabled: Style(
      bgColor: Color(0xffe1e5ea),
      color: Color(0xff637083),
    ),
  ),
  event: Event(onTap: (_) => setState(() => count++)),
  child: '加入购物袋  ·  $count',
)
```

<<< @/../lib/examples/div/disabled.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

只改颜色仍然可以点击。`disabled: true` 才会阻止点击和聚焦，也会取消子组件正在进行的操作。

[让按钮支持键盘操作](../event/input#keyboard) · [设置按钮的读屏提示](./usage#semantics)
