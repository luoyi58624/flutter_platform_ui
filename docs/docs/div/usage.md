# 外观与动画

## 边框、渐变和阴影

切换 Dash、Blend 和 Shade，对比同一张票的三种装饰。

<flutter-preview name="divPaint" expanded>

::: code-group

```dart [Usage]
const Style(
  border: .all(
    borderColor: .new(0xff5664ad),
    borderWidth: 2,
    borderStyle: .dashed,
  ),
  gradient: LinearGradient(
    angle: 110,
    colors: [.new(0xffbcebe6), .new(0xffd8ceff)],
  ),
  boxShadow: [
    .new(
      color: .new(0x525666ab),
      offset: .new(0, 7),
      blurRadius: 14,
    ),
  ],
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/paint.dart [Full example]

:::

</flutter-preview>

## 局部深色主题

选 Night，只让卡片内的背景、字色和问候语变化。

<flutter-preview name="divTheme">

::: code-group

```dart [Usage]
ThemeModeProvider(
  data: const .new(brightness: .dark),
  child: const Div(
    style: .new(
      bgColor: .new(0xfffce9c8),
      color: .new(0xff64401e),
      onDark: .new(
        bgColor: .new(0xff213454),
        color: .new(0xffd5e3fa),
      ),
    ),
    child: 'Good night.',
  ),
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/theme.dart [Full example]

:::

</flutter-preview>

## 容器断点

切换 Narrow 和 Wide。卡片宽度不超过 180 时只保留站数。

<flutter-preview name="divBreakpoint">

::: code-group

```dart [Usage]
BreakpointProvider.container(
  data: const .new(xs: 180, sm: 300),
  child: Builder(
    builder: (context) => Div(
      child: context.xs ? '8 stops' : 'Lake  to  Library    ·    8 stops',
    ),
  ),
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/breakpoint.dart [Full example]

:::

</flutter-preview>

## 百分比宽度与过渡 {#motion}

从 20% 切到 100%，观察进度条的宽度和颜色。

<flutter-preview name="divProgress">

::: code-group

```dart [Usage]
Div(
  style: .new(
    width: complete ? '100%' : '20%',
    height: 16,
    bgColor: complete
        ? const .new(0xff0c8871)
        : const .new(0xff6653b6),
    transition: const [
      .fields(
        {.width, .bgColor},
        .new(milliseconds: 500),
      ),
    ],
  ),
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/progress.dart [Full example]

:::

</flutter-preview>

## 离场完成再移除子树 {#presence}

快速交替点 Hide trip 和 Show trip，让过渡中途反向。

<flutter-preview name="divPresence">

::: code-group

<<< @/../lib/examples/cores/presence.dart#usage [Usage]

<<< @/../lib/examples/cores/presence.dart#implementation [Implementation]

<<< @/../lib/examples/cores/presence.dart [Full example]

:::

</flutter-preview>

## 旋转中心

在 Center 和 Left 之间切换，对比票根左边的位置。

<flutter-preview name="divTransform">

::: code-group

```dart [Usage]
Style(
  transform: .rotate(-0.23),
  transformOrigin: .centerLeft,
)
```

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/div/transform.dart [Full example]

:::

</flutter-preview>

## 按钮的读屏状态 {#semantics}

给[关注按钮](./interaction#选中和按压)的 `semantics` 传入同一个 `toggle`，同步读出选中状态。

```dart
Semantics(
  label: 'Follow',
  button: true,
  toggled: following.value,
  onTap: toggle,
)
```
