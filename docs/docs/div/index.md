# Div 视图

`Div` 是一个基础容器。设置宽度 `width`、高度 `height` 和背景色 `bgColor`，就能画出左边的矩形。中间的矩形只多了一个 `borderRadius`，四个角就变圆了。

把鼠标移到**最右边的矩形**上，或用手指按住它，看看颜色和圆角怎么变化。

<flutter-preview name="divBasic" expanded>

::: code-group

```dart [纯色矩形]
import 'package:core_widgets/cores.dart' show Div;

const rectangle = Div(
  style: .new(
    width: 120,
    height: 80,
    bgColor: .new(0xFF409EFF),
  ),
);
```

```dart [圆角矩形]
import 'package:core_widgets/cores.dart' show Div;

final rectangle = Div(
  style: .new(
    width: 120,
    height: 80,
    bgColor: .new(0xFF409EFF),
    borderRadius: .circular(16), // [!code highlight]
  ),
);
```

```dart [动画变体]
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/style.dart' show Style;

final active = Style(
  bgColor: .new(0xFF805AD5),
  borderRadius: .circular(40),
);

final rectangle = Div(
  style: .new(
    width: 120,
    height: 80,
    bgColor: .new(0xFF409EFF),
    borderRadius: .circular(16),
    onHover: active, // [!code highlight]
    onTap: active, // [!code highlight]
    transition: [.all()], // [!code highlight]
  ),
);
```

<<< @/../lib/examples/div/basic.dart [完整示例]

:::

</flutter-preview>

右边的矩形在悬停（`onHover`）或按住（`onTap`）时使用 `active` 样式。`transition: [.all()]` 让颜色和圆角一起平滑变化。

想知道变化中哪一帧在显示？看[读取 DivElement](./engines#element)。不需要组件树时，也可以[独立解析样式](./engines)或[只画快照](./engines#render)。

## 按钮 {#button}

给圆角矩形加上文字和点击事件，就能做成按钮。从左到右，分别用 `bgColor` 填色、用 `border` 描边，最后只用 `color` 设置字色。

<flutter-preview name="divButton">

::: code-group

<<< @/../lib/examples/div/button.dart#solid{7-8} [实体按钮]

<<< @/../lib/examples/div/button.dart#outlined{7-8} [边框按钮]

<<< @/../lib/examples/div/button.dart#text{6} [文本按钮]

<<< @/../lib/examples/div/button.dart [完整示例]

:::

</flutter-preview>

按住按钮，`style.onTap` 让它变色。松手完成点击后，`event.onTap` 调用 `click` 更新下方的计数。

## 内容对齐

用 `child` 放入文字或组件，再用 `alignment` 调整它的位置。切换下面的三个选项，文字会移动，容器的大小不变。

<flutter-preview name="divPosition">

::: code-group

```dart [靠右]
const Div(
  style: .new(
    width: 240,
    height: 80,
    bgColor: .new(0xffe3f0ff),
    color: .new(0xff174b86),
    alignment: .centerRight, // [!code highlight]
  ),
  child: 'Hello World',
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
  style: .new(
    padding: .all(20), // 文字与边框的距离
    margin: .all(12),  // 边框与外层的距离
    bgColor: .new(0xffffba78),
    border: .all(
      borderWidth: 2,
      borderColor: .new(0xffb96420),
    ),
  ),
  child: 'Hello World',
)
```

<<< @/../lib/examples/div/spacing.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

## 长文只显示两行

用 `maxLines: 2` 限制行数，`textOverflow: .ellipsis` 让超出的文字显示为省略号。点「全文」时，同时取消这两项设置。

<flutter-preview name="divOverflow">

::: code-group

```dart [两行]
const Div(
  style: .new(
    width: 264,
    padding: .all(14),
    fontSize: 15,
    maxLines: 2,
    textOverflow: .ellipsis,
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
      style: .new(
        fontSize: 26,
        fontWeight: .bold,
        color: .new(0xffbb4c1f),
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

[下一步：选中和禁用按钮 →](./interaction) · [查看 Div 的全部参数](./api#div)
