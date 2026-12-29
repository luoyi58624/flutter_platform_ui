# 外观与动画

## 边框、渐变和阴影

同一张票，虚线画在边缘，渐变铺在背景上，阴影落在下方。三个效果也可以一起用。

<flutter-preview name="divPaint" expanded>

::: code-group

```dart [三种写法]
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

<<< @/../lib/examples/div/paint.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

要把阴影画在票内，给 `BoxShadow` 加上 `inset: true`。[查看边框与阴影参数](./paint)

连续的列表行在分数缩放下可能露出一条细缝。只需对齐直角底色、边框和轮廓时，开启 [StyleOptions](./style#styleoptions) 的 `snapDecoration`。这样相邻行的装饰会落到同一条物理像素边界，文字、命中区和语义范围保持原位。需要整盒对齐时改用 `pixelSnap`。

## 只让一张卡片切换深色

点「夜晚」。外面的按钮保持原样，卡片换了背景、字色和问候语。`ThemeModeProvider` 只影响它包住的内容。

<flutter-preview name="divTheme">

::: code-group

```dart [夜间配色]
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
    child: '晚安，明天见。',
  ),
)
```

<<< @/../lib/examples/div/theme.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

只改外观用 `onDark`。文案也要变时，在卡片内部用 `Div.of(context).isDark` 判断。用外面的 `context` 读不到卡片自己的设置。

## 卡片变窄时，缩短站名

宽卡片显示起点、终点和站数。宽度不超过 180 时，只保留「共 8 站」。这里看的是卡片有多宽，不是屏幕有多宽。

<flutter-preview name="divBreakpoint">

::: code-group

```dart [用法]
BreakpointProvider.container(
  data: const .new(xs: 180, sm: 300),
  child: Builder(
    builder: (context) => Div(
      child: context.xs ? '共 8 站' : '东湖路  →  市图书馆    ·    共 8 站',
    ),
  ),
)
```

<<< @/../lib/examples/div/breakpoint.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

::: details 要根据窗口宽度调整怎么办？
用 `BreakpointProvider` 代替 `BreakpointProvider.container`。默认的 `xs`、`sm`、`md`、`lg`、`xl` 分别表示宽度不超过 320、640、1024、1920、2560。例如宽度 600 时，`sm` 和 `md` 都成立。

用 `.container` 时，父组件必须给出有限的最大宽度。[查看断点设置](./environment#breakpointdata)
:::

## 让进度条平滑变长 {#motion}

从 20% 切到 100%。`transition` 让宽度和颜色在半秒内逐渐变化。把它去掉，进度条就会直接跳到终点。

<flutter-preview name="divProgress">

::: code-group

```dart [用法]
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

<<< @/../lib/examples/div/progress.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

`'20%'` 表示可用宽度的五分之一，父组件需要有确定的宽度。只让宽度平滑变化，可以写 `transition: [.field(.width)]`。想控制中间每一步，见[关键帧动画](./motion#animation)。

## 离场完成再移除子树 {#presence}

[`Transition`](./motion#transition) 从 `core_widgets/cores.dart` 导入，字段过渡配置
[`TransitionStyle`](./motion#transitionstyle) 从 `core_widgets/style.dart` 导入。
旧代码中的 `Transition.all()` 改为 `TransitionStyle.all()`；在 `Style.transition` 中直接写 `[.all()]` 即可。

让组件一直留在树上，只切换 `show`。首次显示从 `starting` 过渡到 `enter`，
隐藏时切换到 `leave`。如果直接用 `if (visible)` 移除整个组件，离场就没有机会播放。

```dart
Transition(
  show: visible,
  enter: const .new(
    opacity: 1,
    transform: .translateY(0),
    starting: .new(opacity: 0, transform: .translateY(-20)),
    transition: [.fields({.opacity, .transform})],
  ),
  leave: const .new(
    opacity: 0,
    transform: .translateY(-20),
    transition: [.fields({.opacity, .transform})],
  ),
  onAfterLeave: removeOverlay,
  child: panel,
)
```

离场途中重新显示会保留子树，不调用旧的 `onAfterLeave`。只有根节点的动画参与等待，
子组件自己的循环动画不会阻止移除。

## 改变旋转中心

在「绕中心」和「绕左边」之间切换，注意票根左边的位置。两次旋转的角度相同，固定不动的点由 `transformOrigin` 决定。

<flutter-preview name="divTransform">

::: code-group

```dart [绕左边]
Style(
  transform: .rotate(-0.23),
  transformOrigin: .centerLeft,
)
```

<<< @/../lib/examples/div/transform.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

## 让读屏软件读出按钮状态 {#semantics}

[关注按钮](./interaction#选中和按压)变绿后，读屏用户也需要知道关注是否成功。给按钮一个固定名称，用 `toggled` 表示是否已关注。

```dart
Semantics(
  label: '关注更新',
  button: true,
  toggled: following,
  onTap: toggle,
)
```

把它传给 `Div.semantics`。让读屏操作和 `Event.onTap` 调用同一个 `toggle`，两种方式的结果就一致。

::: details 其他读屏设置
| 想让读屏软件知道什么？ | 参数 |
| --- | --- |
| 名称、操作提示、当前值和朗读方向 | `label`、`hint`、`value`、`textDirection` |
| 控件类型、链接地址 | `role`、`button`、`link`、`linkUrl`、`image`、`header` |
| 可用、选中、勾选、开关、展开状态 | `enabled`、`selected`、`checked`、`toggled`、`expanded` |
| 点击、长按时执行什么 | `onTap`、`onLongPress` |
| 哪些内容要单独读、合并读或跳过 | `container`、`explicitChildNodes`、`mergeDescendants`、`exclude` |
| 是否阻止子项操作、屏蔽下层内容 | `blockUserActions`、`blockPreviousSemantics` |
| 朗读顺序和语言 | `indexInParent`、`localeForSubtree` |

已传入完整的 `properties` 时，不要再单独传 `label`、`button`、`onTap` 等参数。[查看 Semantics 参数](./environment#semantics)
:::
