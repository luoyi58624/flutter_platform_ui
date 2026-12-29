<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 过渡与动画

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/style.dart';
```

用 `Transition` 控制[子树进退场](./usage#presence)，用 `TransitionStyle` 声明[字段过渡](./usage#motion)，用 `animation` 指定关键帧。

## Transition {#transition}

用一个 `Div` 承载进退场动画，离场结束后才移除子树。 首次显示时使用 `enter` 的 `Style.starting` 和 `Style.transition`， 隐藏时可通过 `reverse` 倒放入场，或通过 `leave` 指定独立的退场样式。 中途换向保留子树。独立的进退场关键帧每次换向都会从头播放。 只等待根节点的字段过渡和关键帧停表，不等待子树。循环动画应放在 `child` 中。

继承 `flutter.StatefulWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 Transition 的完整长签名与默认参数
```dart
const Transition({
  Key? key,
  required bool show,
  required Style enter,
  Style? leave,
  bool reverse = false,
  Event? event,
  VoidCallback? onAfterEnter,
  VoidCallback? onAfterLeave,
  required Widget child,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Transition(…)` | 创建受 `show` 控制的进退场组件。 |
| `final bool show` | 是否显示。初始为 false 时不挂载子树，也不触发离场回调。 |
| `final Style enter` | 入场及显示期间的完整样式。 |
| `final Style? leave` | 离场期间的完整样式。未指定且 `reverse` 为 false 时直接移除。 |
| `final bool reverse` | 沿入场曲线退回 `Style.starting`，与 `leave` 互斥。 每个字段从自己的进度倒放，不重复等待入场延迟。有限关键帧也沿原时间线返回。 |
| `final Event? event` | 传给根 `Div` 的事件配置，例如让遮罩的空白区域透传给路由。 |
| `final VoidCallback? onAfterEnter` | 入场完成后调用一次。中途改为隐藏不会触发。 |
| `final VoidCallback? onAfterLeave` | 离场完成后调用一次，可在此关闭路由或移除浮层。中途重新显示不会触发。 |
| `final Widget child` | 离场期间保留但禁用交互的内容。 |
| `State<Transition> createState()` | 跟踪当前阶段和离场期间仍需保留的子树。 |

## TransitionStyle {#transitionstyle}

字段过渡声明。`Style.transition` 的元素类型。

::: details 展开 TransitionStyle 的完整长签名与默认参数
```dart
const TransitionStyle.field(
  TransitionField field, [
  Duration duration = const .new(milliseconds: 250),
  Curve curve = Curves.ease,
  Duration delay = .zero,
])

const TransitionStyle.fields(
  Set<TransitionField> fields, [
  Duration duration = const .new(milliseconds: 250),
  Curve curve = Curves.ease,
  Duration delay = .zero,
])

const TransitionStyle.all([
  Duration duration = const .new(milliseconds: 250),
  Curve curve = Curves.ease,
  Duration delay = .zero,
])
```
:::

| 声明 | 说明 |
| --- | --- |
| `TransitionStyle.field(…)` | 单字段过渡。 |
| `TransitionStyle.fields(…)` | 多字段过渡。入参须为 Set 以保证 O(1) 命中（const Set literal `{...}` 即可）。 |
| `TransitionStyle.all(…)` | 所有字段过渡。 |
| `final Duration duration` | 过渡时长。 |
| `final Curve curve` | 缓动曲线。 |
| `final Duration delay` | 延迟。 |
| `Iterable<TransitionField> get fields` | 适用的字段集（仅 `TransitionStyle.fields` 用到，公开为 Iterable 以兼容旧 API）。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool covers(TransitionField field)` | 是否覆盖某字段。 |
| `bool explicitlyCovers(TransitionField field)` | 是否通过 `TransitionStyle.field` 或 `TransitionStyle.fields` 显式指定该字段，不含 `TransitionStyle.all`。 |
| `bool ==(Object other)` | 比较是否相等。 |

## TransitionField {#transitionfield}

所有可动画字段的 ID 枚举。

| 声明 | 说明 |
| --- | --- |
| `static const TransitionField color` | 文本色。 |
| `static const TransitionField fontSize` | 字号。 |
| `static const TransitionField fontWeight` | 字重。 |
| `static const TransitionField fontStyle` | 字形（斜体）。 |
| `static const TransitionField fontFamily` | 字体族。 |
| `static const TransitionField lineHeight` | 行高（`TextStyle.height` 倍数）。 |
| `static const TransitionField letterSpacing` | 字符间距。 |
| `static const TransitionField textAlign` | 文本对齐。 |
| `static const TransitionField textShadow` | 文本阴影列表。 |
| `static const TransitionField textDecorationLine` | 文本装饰（下划线 / 中划线 等）。 |
| `static const TransitionField textDecorationColor` | 装饰线颜色（独立于文字色）。 |
| `static const TransitionField textDecorationStyle` | 装饰线样式（实线/虚线/波浪线等）。 |
| `static const TransitionField fontFamilyFallback` | 字体回退族列表（fontFamily 失败时按序尝试）。 |
| `static const TransitionField fontFeatureSettings` | OpenType 字体特性（`tnum`/`liga`/`smcp` 等）。 |
| `static const TransitionField textBackgroundColor` | 文本背景色（vs `bgColor` 是节点背景）。 |
| `static const TransitionField softWrap` | 是否允许软换行。 |
| `static const TransitionField textOverflow` | 文本溢出策略。 |
| `static const TransitionField maxLines` | 最大行数。 |
| `static const TransitionField fontVariationSettings` | Variable Font 的可变轴（`wght` / `wdth` 等）。继承字段。 |
| `static const TransitionField direction` | 文本方向（LTR / RTL）。 |
| `static const TransitionField cursor` | 鼠标光标。 |
| `static const TransitionField iconSize` | 图标字号（独立于文本字号通道，图标 glyph 专用）。 |
| `static const TransitionField iconColor` | 图标颜色（独立于文字色通道，图标 glyph 专用）。 |
| `static const TransitionField width` | 节点宽度（像素）。 |
| `static const TransitionField height` | 节点高度（像素）。 |
| `static const TransitionField widthFactor` | auto 宽度相对自然盒宽度的系数。Layout 影响。 |
| `static const TransitionField heightFactor` | auto 高度相对自然盒高度的系数。Layout 影响。 |
| `static const TransitionField bgColor` | 节点背景色。 |
| `static const TransitionField padding` | 内边距。影响布局。 |
| `static const TransitionField margin` | 外边距。影响布局。 |
| `static const TransitionField alignment` | 单 child 在容器内的对齐（Flutter `Container.alignment` 语义）。Layout 影响。 |
| `static const TransitionField border` | 边框。Paint-only（2026-07-04 用户裁决：border 仅绘制，不参与布局）。 |
| `static const TransitionField borderRadius` | 圆角。Paint-only（不影响 box 尺寸）。`BorderRadiusGeometry` 自研类型，吸收旧 round / circle 枚举值（独立 transition 通道随之消失， 单 borderRadius 通道 last-wins，计划 §0.7 用户知情接受）。 |
| `static const TransitionField clipPath` | 自定义裁剪形状（`CustomClipper`&lt;Path>）。Paint-only，lerp = step。 |
| `static const TransitionField boxShadow` | 盒阴影列表。Paint-only。 |
| `static const TransitionField minWidth` | 最小宽度约束。Layout 影响。 |
| `static const TransitionField maxWidth` | 最大宽度约束。Layout 影响。 |
| `static const TransitionField minHeight` | 最小高度约束。Layout 影响。 |
| `static const TransitionField maxHeight` | 最大高度约束。Layout 影响。 |
| `static const TransitionField opacity` | 透明度（0~1）。Paint-only。 |
| `static const TransitionField transform` | 变换矩阵。Paint-only。 |
| `static const TransitionField transformOrigin` | 变换原点对齐。Paint-only。 |
| `static const TransitionField clipBehavior` | 裁剪行为。Paint-only。 |
| `static const TransitionField gradient` | 渐变背景（线性 / 径向 / 扫描）。Paint-only。在 backgroundImage 之上、children 之下。 |
| `static const TransitionField backgroundImage` | 背景图（DecorationImage 含 image/fit/alignment/repeat）。Paint-only。 在 bgColor 之上、gradient 之下。 |
| `static const TransitionField outline` | 轮廓描边（`Outline` 聚合宽度、颜色、渐变、偏移与扩散方式）。 Paint-only。**永远不影响 layout**。 |
| `static const TransitionField aspectRatio` | 宽高比（width÷height）。Layout 影响 —— 与 width/height/min-max 协同。 |
| `static const TransitionField filter` | 自身滤镜（`Filter` 聚合：blur / saturate / brightness / contrast / grayscale / sepia / invert / hueRotate / opacity）。Paint-only。 作用于节点全部视觉，模糊溢出边界不裁剪。 |
| `static const TransitionField backdropFilter` | backdrop filter（毛玻璃 / 背景模糊，`Filter` 聚合）。Paint-only。 默认按节点视觉边界裁剪滤镜区域，且不影响 shadow / border / outline。 |
| `static const List<TransitionField> values` | 按声明顺序列出全部枚举值。 |
| `final bool isInherited` | **内部协作** · 是否随父快照向后代传播。当前层仍可显式覆盖。 |
| `final bool affectsLayout` | **内部协作** · 是否影响文字排版或盒子约束。 |
| `final bool affectsPaint` | **内部协作** · 是否影响绘制；与布局标记独立，文字溢出同时影响两者。 |

## Animation {#animation}

关键帧动画声明。`Style.animation` 的元素类型 —— CSS `animation` 简写 + `@keyframes` 的合体（无命名层，keyframes 直接内联）。

::: details 展开 Animation 的完整长签名与默认参数
```dart
const Animation({
  required Map<int, Style> keyframes,
  required Duration animationDuration,
  Curve animationTimingFunction = Curves.ease,
  Duration animationDelay = Duration.zero,
  double animationIterationCount = 1,
  AnimationDirection animationDirection = AnimationDirection.normal,
  AnimationFillMode animationFillMode = AnimationFillMode.none,
  bool animationPlayState = false,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Animation(…)` | 创建关键帧动画声明。 |
| `final Map<int, Style> keyframes` | 关键帧表：offset 百分比整数（0..100）→ 样式帧。表本身即 CSS `@keyframes` 块。 帧的**身份锚**：rebuild 时 runner 按「keyframes 相等」判定是否同一动画 （等价 CSS 的 animation-name 不变）——仅改 timing 参数（animationDuration / animationPlayState 等）原地更新不重启；keyframes 变了才视为新动画从头播。 |
| `final Duration animationDuration` | 单次迭代时长（CSS `animation-duration`）。 非正值时不循环：有限动画在延迟后直接进入结束态，仍遵循填充模式； 无限动画不施加关键帧样式，也不请求动画帧。 |
| `final Curve animationTimingFunction` | 逐段缓动（CSS `animation-timing-function`，默认 ease）。 |
| `final Duration animationDelay` | 起播延迟（CSS `animation-delay`）。 |
| `final double animationIterationCount` | 迭代次数（CSS `animation-iteration-count`）：可为小数；`double.infinity` = 无限循环。默认 1。 |
| `final AnimationDirection animationDirection` | 播放方向（CSS `animation-direction`）。 |
| `final AnimationFillMode animationFillMode` | 填充模式（CSS `animation-fill-mode`）。 |
| `final bool animationPlayState` | 播放状态（CSS `animation-play-state`）：true 为 paused，false 为 running。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `static bool keyframesEqual(Map<int, Style> a, Map<int, Style> b)` | keyframes 表逐项相等（offset 集合 + 每帧 Style ==）。 runner 用它做「同一动画」判定（保时钟不重启），公开是因为白盒测试与 runner 不在同一 library。 |

## AnimationDirection {#animationdirection}

CSS `animation-direction`。

| 声明 | 说明 |
| --- | --- |
| `static const AnimationDirection normal` | 每次迭代都从 0% 播到 100%。 |
| `static const AnimationDirection reverse` | 每次迭代都从 100% 播到 0%。 |
| `static const AnimationDirection alternate` | 奇偶迭代交替正反（第 0 次正向）。 |
| `static const AnimationDirection alternateReverse` | 奇偶迭代交替反正（第 0 次反向）。 |
| `static const List<AnimationDirection> values` | 按声明顺序列出全部枚举值。 |

## AnimationFillMode {#animationfillmode}

CSS `animation-fill-mode`。

| 声明 | 说明 |
| --- | --- |
| `static const AnimationFillMode none` | delay 期与结束后都不施加关键帧样式（回落 base）。 |
| `static const AnimationFillMode forwards` | 结束后停在最后一帧（按 direction / iterationCount 映射的终点进度）。 |
| `static const AnimationFillMode backwards` | delay 期提前施加第一帧（按 direction 映射的起点进度）。 |
| `static const AnimationFillMode both` | `forwards` + `backwards`。 |
| `static const List<AnimationFillMode> values` | 按声明顺序列出全部枚举值。 |
