# Div 视图

`Div` 是一个容器，可以放文字、图标，也可以放另一个组件。

比如订单列表里的「已送达」标签。把文字写在 `child` 里，用 `style` 给它加上浅绿色背景和圆角。`padding` 让文字离左右两边各 12 像素，离上下两边各 6 像素。

<flutter-preview name="divBasic">

<<< @/../lib/examples/div/tag.dart

</flutter-preview>

## 把标签放到右边

把刚才的 `DeliveryTag` 放进一个更宽的 `Div`。点「靠右」，标签会移到灰色区域的右侧。这里改的是外层容器的 `alignment`，标签本身不用改。

<flutter-preview name="divPosition">

::: code-group

```dart [靠右]
const Div(
  style: Style(
    width: 280,
    height: 72,
    alignment: Alignment.centerRight,
    padding: EdgeInsets.all(16),
    bgColor: Color(0xfff1f3f7),
  ),
  child: DeliveryTag(),
)
```

<<< @/../lib/examples/div/position.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

## 内边距和外边距

看棕色边框。`padding` 在框内留白，露出橙色背景；`margin` 在框外留白，露出外层的紫色背景。

<flutter-preview name="divSpacing">

::: code-group

```dart [用法]
const Div(
  style: Style(
    padding: EdgeInsets.all(20), // 文字与边框的距离
    margin: EdgeInsets.all(12),  // 边框与外层的距离
    bgColor: Color(0xffffba78),
    border: Border.all(
      borderWidth: 2,
      borderColor: Color(0xffb96420),
    ),
  ),
  child: '周六 14:00',
)
```

<<< @/../lib/examples/div/spacing.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

## 长文只显示两行

把 `maxLines` 设为 2，再用 `TextOverflow.ellipsis` 把两行放不下的文字换成省略号。点「全文」时，要同时取消行数限制和省略号。

<flutter-preview name="divOverflow">

::: code-group

```dart [两行]
const Div(
  style: Style(
    width: 264,
    padding: EdgeInsets.all(14),
    fontSize: 15,
    maxLines: 2,
    textOverflow: TextOverflow.ellipsis,
  ),
  child: '今晚八点，天台放映《海边的夏天》。'
      '带上一件薄外套，露天座位有点凉。'
      '下雨就改到一楼小剧场。',
)
```

<<< @/../lib/examples/div/overflow.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

## 单独突出一个数字

把句子拆成三段，只有中间的「3」需要单独设置颜色和字号。列表里的内容排在同一行；要把数字放到下一行，换成 `Column`。

<flutter-preview name="divContent">

::: code-group

```dart [混排]
const Div(
  child: [
    '还剩 ',
    Text(
      '3',
      style: Style(
        fontSize: 26,
        fontWeight: .bold,
        color: Color(0xffbb4c1f),
      ),
    ),
    ' 张票',
  ],
)
```

<<< @/../lib/examples/div/content.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

[下一步：给 Div 加上点击事件 →](./interaction) · [查看 Div 的全部参数](./api#div)
