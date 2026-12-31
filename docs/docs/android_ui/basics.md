# Material 2 / 3 · 按钮、卡片与列表

## 按钮外观与主题色

本页预览默认使用 M2。选一个颜色标签，对比默认、填充、描边和文字按钮。想在同一页面切换两套外观，试试[版本对照](./#versions)。

M3 的 `Button` 默认高 40、圆角 20。省略 `type` 时默认按钮带投影，指定 `type` 时用实心填充。`variant: .flat` 使用浅色调填充，`.outline` 和 `.text` 保持透明背景。

<flutter-preview name="m2Variants">

::: code-group

<<< @/../lib/examples/android_ui/variants.dart#usage [Usage]

<<< @/../lib/examples/android_ui/variants.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/variants.dart [Full example]

:::

</flutter-preview>

## 局部主题色

切换 **Lake → Clay → Plum**，观察两颗按钮和一组单选按钮。外层只注入一份 `Tokens.button: ButtonThemeData(...)`：

- `Button`、`Flat` 和 `AndroidButtonGroup` 一起从 36 增高到 52，圆角从 4 变到 26。
- 左边使用默认外观，右边用 `variant: .flat`。在 M2 下两者共用底色，只有左边有投影。实例 `style` 最后合并。
- **One / Two** 是描边按钮组，外框和中间分隔线的宽度一起从 1 变到 3，只有整组的外角变圆。

默认值在 `AndroidComponents.style` 的 `vars` 中。用 `Components.instance.style` 查看预设；用 `Div.of(context).getVar<ButtonThemeData>(Tokens.button)` 查看应用明暗模式和局部覆盖后的值。

先选 **Two**，再切换开关或点任一独立按钮移除局部主题。主色和选中项不变，两个按钮都恢复浅灰底，按钮和按钮组都回到 M2 默认的 36 高、6 圆角。

M2 浅色模式下，默认投影和平面按钮的背景是 `#EEEEEE`。填充色依次优先使用 `style.bgColor`、`type` 对应的语义色和按钮主题的 `bgColor`。禁用色根据按钮主题的底色计算。M3 禁用时，填充底色和描边取正文色的 12% 不透明度，文字和图标取 38%。

一组按钮共用的值放在上层 `Div` 的 `vars` 里。只想改一颗按钮，直接写它的 `style`，例如 `style: .new(borderRadius: .circular(8))`。按钮自己的 `vars` 传给后代，不参与自身取值。

<flutter-preview name="m2Theme">

::: code-group

<<< @/../lib/examples/android_ui/theme.dart#usage [Usage]

<<< @/../lib/examples/android_ui/theme.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/theme.dart [Full example]

:::

</flutter-preview>

## 整行按钮 · 加载与禁用

保存一次草稿，等待结束后再重置。

<flutter-preview name="m2Save">

::: code-group

<<< @/../lib/examples/android_ui/save.dart#usage [Usage]

<<< @/../lib/examples/android_ui/save.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/save.dart [Full example]

:::

</flutter-preview>

## 按钮波纹 {#ripple}

给自定义 `Div` 配好样式和事件，末尾加一次 `.withRipple()`。**不需要再写悬停底色、按压底色，也不用把字色复制到变量里。** Android 的 `Button` 已经调用了这个扩展。

默认读取入口注入的 `AndroidComponents.version`。如果只想改变这一颗按钮的反馈，直接传同一个 `AndroidVersion` 枚举，不用换主题。下面三种写法任选一种：

```dart
final button = Div(event: .new(onTap: (_) {}), child: 'Save');
final themed = button.withRipple();
final solid = button.withRipple(version: .m2);
final patterned = button.withRipple(version: .m3);
```

在画廊的 **操作 → 按钮 → 波纹对照** 里，按住按钮边缘。M2 是从落点扩散的纯色圆。M3 的颗粒跟着波前向外扩散，450 毫秒后只剩柔和的底色，松开后用 375 毫秒淡出。轻点也会走完入场。切换顶栏版本时，只有「跟随」会在下一次按下时换波纹。

![画廊实录：先轻点左下角，再长按右上角。左为 M2，右为 M3。](./ripple.gif)

默认用实际文字色画反馈：M2 悬停层的不透明度是 4%，波纹最高 25%；M3 悬停层为 8%，波纹底色最高 10%，白色颗粒单独着色。圆角和裁剪路径跟随原视图，背景、边框、阴影、点击和焦点仍由原视图处理。

波纹参数只在调用 `.withRipple(...)` 时指定，不在组件构造函数里重复声明。`Button` 的反馈跟随文字色，`AndroidIconButton` 的反馈跟随图标色。指定 `style.onHover.bgColor` 后，扩展不会再叠加悬停色。

如果需要让反馈色和文字色不同，在自定义 `Div` 的 `.withRipple()` 上用 `color`、`opacity` 调波纹，用 `hoverColor`、`hoverOpacity` 调悬停。例如 `.withRipple(hoverOpacity: 0, opacity: .12)` 只在按下时画较浅的波纹。

扩展监听的是冒泡事件。如果想避免点中行内按钮时也触发整行，把拦截放在外面：`StopPropagation(child: button.withRipple())`。如果在按钮自己的 `onTapDown` 里停止冒泡，外层就收不到按下事件，也不会出现波纹。

### 点击后立刻加载，进度环应该画在哪一层？

轻点上面的 **Save draft**。进度环出现时，刚才按下的波纹还没消失。下面把暗色主题下同一颗实心按钮停在点击后 400 毫秒，**只看中间的灰色进度环**。

| 波纹盖住环 | 环在波纹上方 |
| --- | --- |
| ![波纹压暗了进度环](./ripple-over.png) | ![进度环不受波纹染色](./ripple-under.png) |
| 环与背景的对比度 2.49:1 | 环与背景的对比度 4.04:1 |

这是绘制顺序的对照，底色、环色和动画相同。右图只把进度环移到波纹上方。现在 `Button` 用同样的顺序绘制，原来的文字留在下面占位，按钮不会变宽或变窄。直接以 `loading: true` 启动时没有上一圈波纹，也就看不到这个差别。

### 波纹范围如何跟随按钮尺寸？ {#tap-area}

分别按住 **Normal** 和 **Tall** 的边缘，再松手。左边按钮高 36，右边按钮高 72，波纹在各自的圆角内扩散。每次点击只更新对应的 **Taps**。

<flutter-preview name="m2Ripple">

::: code-group

<<< @/../lib/examples/android_ui/ripple.dart#usage [Usage]

<<< @/../lib/examples/android_ui/ripple.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/ripple.dart [Full example]

:::

</flutter-preview>

点击范围和波纹裁剪都跟随按钮自身的尺寸。[移动邮件确认框](./feedback#抽屉与确认框) 的操作间距由确认框布局负责，点击留白不会激活按钮。

### 哪些定位已经由扩展处理？

- 在[标签筛选](./forms#单选、复选与标签筛选)中按住 **Fri**，等波纹铺满再松手。勾号让标签变宽，扩展按新尺寸调整原来那一圈，避免新增区域留白。
- 按住同一示例的 **Design** 文字，波纹只出现在复选框上（`indicator`）。点[整行开关](#整行开关与行尾开关)的 **Alerts**，波纹跟着滑块移动（`follow`）。这些都不需要在按钮里单独算位置。

## 单选份数与图标按钮 {#buttons}

选份数，点 Add 加入清单，用撤销图标减一份。

<flutter-preview name="m2Buttons">

::: code-group

<<< @/../lib/examples/android_ui/buttons.dart#usage [Usage]

<<< @/../lib/examples/android_ui/buttons.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/buttons.dart [Full example]

:::

</flutter-preview>

## 多选按钮组 · 实时排版

组合 B、A 和 A+，分别控制粗体、颜色和字号。

<flutter-preview name="m2Filters">

::: code-group

<<< @/../lib/examples/android_ui/filters.dart#usage [Usage]

<<< @/../lib/examples/android_ui/filters.dart [Full example]

:::

</flutter-preview>

## 卡片 · 选中与描边

切换套餐再提交，查看提示。

<flutter-preview name="m2Cards">

::: code-group

<<< @/../lib/examples/android_ui/cards.dart#usage [Usage]

<<< @/../lib/examples/android_ui/cards.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/cards.dart [Full example]

:::

</flutter-preview>

## 整行开关与行尾开关

点 Alerts 标题切换总开关，Sound 只响应行尾开关。

<flutter-preview name="m2Settings">

::: code-group

<<< @/../lib/examples/android_ui/settings.dart#usage [Usage]

<<< @/../lib/examples/android_ui/settings.dart#list [List tiles]

<<< @/../lib/examples/android_ui/settings.dart [Full example]

:::

</flutter-preview>
