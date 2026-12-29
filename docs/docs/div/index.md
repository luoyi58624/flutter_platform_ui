# Div 视图

## 纯色、圆角与过渡

悬停或按住最后一个矩形，对比背景色和圆角的变化。

<flutter-preview name="divBasic" expanded>

::: code-group

```dart [Usage]
import 'package:core_widgets/cores.dart' show Div;

const rectangle = Div(
  style: .new(
    width: 120,
    height: 80,
    bgColor: .new(0xFF409EFF),
  ),
);
```

```dart [Rounded]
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

```dart [Animated]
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

<<< @/../lib/examples/div/basic.dart [Full example]

:::

</flutter-preview>

## 按钮 {#button}

依次点击 Solid、Outline 和 Text。按下时改变外观，松开后更新次数。

<flutter-preview name="divButton">

::: code-group

<<< @/../lib/examples/div/button.dart#usage [Usage]

<<< @/../lib/examples/div/button.dart#implementation [Implementation]

<<< @/../lib/examples/div/button.dart#solid [Solid]

<<< @/../lib/examples/div/button.dart#outlined [Outline]

<<< @/../lib/examples/div/button.dart#text [Text]

<<< @/../lib/examples/div/button.dart [Full example]

:::

</flutter-preview>

## 内容对齐

切换 Left、Center 和 Right，只移动文字，不改变容器宽度。

<flutter-preview name="divPosition">

::: code-group

```dart [Usage]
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

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/position.dart [Full example]

:::

</flutter-preview>

## 内边距和外边距

选 Inner 看框内的橙色留白，选 Outer 看框外的紫色留白。

<flutter-preview name="divSpacing">

::: code-group

```dart [Usage]
const Div(
  style: .new(
    padding: .all(20), // Inside the border
    margin: .all(12),  // Outside the border
    bgColor: .new(0xffffba78),
    border: .all(
      borderWidth: 2,
      borderColor: .new(0xffb96420),
    ),
  ),
  child: 'Hello World',
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/spacing.dart [Full example]

:::

</flutter-preview>

## 长文与省略号

在一行、两行和全文之间切换。

<flutter-preview name="divOverflow">

::: code-group

```dart [Usage]
const Div(
  style: .new(
    width: 264,
    padding: .all(14),
    fontSize: 15,
    maxLines: 2,
    textOverflow: .ellipsis,
  ),
  child: 'Tonight at eight, join us on the roof for a film by the sea. '
      'Bring a light jacket for the evening breeze. '
      'If it rains, we will move indoors to the ground floor.',
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/overflow.dart [Full example]

:::

</flutter-preview>

## 文字、富文本与组件

试试 Rich 给数字单独上色，再选 Stack 把数字放到下一行。

<flutter-preview name="divContent">

::: code-group

```dart [Usage]
const Div(
  child: [
    'Only ',
    Text(
      '3',
      style: .new(
        fontSize: 26,
        fontWeight: .bold,
        color: .new(0xffbb4c1f),
      ),
    ),
    ' left',
  ],
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/content.dart [Full example]

:::

</flutter-preview>

[选中和禁用](./interaction) · [读取当前帧](./engines#element) · [定制 Button](../core_widgets/base_widgets/button)
