# Div 视图

`Div` 是一个基础容器。设置宽度 `width`、高度 `height` 和背景色 `bgColor`，就能画出左边的矩形。中间的矩形只多了一个 `borderRadius`，四个角就变圆了。

把鼠标移到**最右边的矩形**上，或用手指按住它，看看颜色和圆角怎么变化。

<flutter-preview name="divBasic">

::: code-group

```dart [纯色矩形]
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

const rectangle = Div(
  style: Style(
    width: 120,
    height: 80,
    bgColor: Color(0xFF409EFF),
  ),
);
```

```dart [圆角矩形]
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

const rectangle = Div(
  style: Style(
    width: 120,
    height: 80,
    bgColor: Color(0xFF409EFF),
    borderRadius: BorderRadius.all(Radius.circular(16)), // [!code highlight]
  ),
);
```

```dart [动画变体]
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style, Transition;

const active = Style(
  bgColor: Color(0xFF805AD5),
  borderRadius: BorderRadius.all(Radius.circular(40)),
);

const rectangle = Div(
  style: Style(
    width: 120,
    height: 80,
    bgColor: Color(0xFF409EFF),
    borderRadius: BorderRadius.all(Radius.circular(16)),
    onHover: active, // [!code highlight]
    onTap: active, // [!code highlight]
    transition: [Transition.all(Duration(milliseconds: 300))], // [!code highlight]
  ),
);
```

<<< @/../lib/examples/div/basic.dart [完整示例]

:::

</flutter-preview>

右边的矩形在悬停（`onHover`）或按住（`onTap`）时使用 `active` 样式。`transition` 让变化在 300 毫秒内完成。

## 内容对齐

用 `child` 放入文字或组件，再用 `alignment` 调整它的位置。切换下面的三个选项，文字会移动，容器的大小不变。

<flutter-preview name="divPosition">

::: code-group

```dart [靠右]
const Div(
  style: Style(
    width: 240,
    height: 80,
    bgColor: Color(0xffe3f0ff),
    color: Color(0xff174b86),
    alignment: Alignment.centerRight, // [!code highlight]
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
  style: Style(
    padding: EdgeInsets.all(20), // 文字与边框的距离
    margin: EdgeInsets.all(12),  // 边框与外层的距离
    bgColor: Color(0xffffba78),
    border: Border.all(
      borderWidth: 2,
      borderColor: Color(0xffb96420),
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
