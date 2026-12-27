# Scroll 滚动

给一组内容限定高度，放进 `Scroll`，放不下的部分就能上下滚动。把 `scrollDirection` 改成 `.horizontal`，就能左右滚动。

试试下面两组色块：**蓝色上下滚，绿色左右滚**。触屏直接拖动；鼠标在绿色区域按住 Shift 再滚动滚轮。

<flutter-preview name="scrollBasic">

::: code-group

<<< @/../lib/examples/scroll/basic.dart#vertical [上下滚动]

<<< @/../lib/examples/scroll/basic.dart#horizontal [左右滚动]

<<< @/../lib/examples/scroll/basic.dart [完整示例]

:::

</flutter-preview>

`spacing` 是相邻两项之间的空隙，首尾留白用 `padding`。竖向列表里每行默认撑满宽度，横向列表里每列默认撑满高度。

## 已经有一块内容 {#single}

已有一段文字、表单或弹窗正文，用 `Scroll.single` 包住它，不用手动拆成一行行的组件。

点一下「十六行文字」。蓝色区域长到 160 像素就不再变高，往下滚才能看到最后一行。切回「两行文字」，高度又会跟着正文收缩。

<flutter-preview name="scrollSingle">

::: code-group

<<< @/../lib/examples/scroll/single.dart#body [限制最大高度]

<<< @/../lib/examples/scroll/single.dart [完整示例]

:::

</flutter-preview>

如果父级是 `Column`，通常用 `Expanded` 包住滚动区，让它使用剩余高度。**别把 `Expanded` 放在纵向滚动的正文中**：正文可以一直向下排，没有确定的“剩余高度”可供分配。

## 回到开头，滚到末尾 {#position}

把 `ScrollDriver` 交给 `controller`。`jumpTo` 立即移动，`animateTo` 按指定时长移动。点“滚到末尾”，动画没结束时再点“回到开头”，后一次操作会打断前一次。

<flutter-preview name="scrollPosition">

::: code-group

<<< @/../lib/examples/scroll/position.dart [控制位置]

<<< @/../lib/examples/scroll/action.dart [示例按钮]

:::

</flutter-preview>

在 `State` 里创建控制器，并在 `dispose` 里释放。只想让用户滑动时，省略 `controller` 即可。

- **读位置**：`driver.attached` 为真后可读 `driver.offset`。它是移动距离，不是行号。
- **读范围**：首帧布局后，`driver.position.hasDimensions` 才为真。开头是 `minScrollExtent`，末尾是 `maxScrollExtent`。使用 `center` 时，开头可能小于零。
- **追加内容**：`pinToEnd: true` 只让原来就在末尾的人跟着新内容往下走。已经向上翻看旧内容时，不会被拉回底部。
- **键盘**：示例开启了 `primary: true`。用 Tab 聚焦正文后，可以按方向键、Page Up、Page Down、Home、End。普通列表默认不占用这些键。

### 只关心滚动发生了什么

把 `ScrollObserver` 放在要观察的滚动区外面。`onScroll` 在偏移变化时触发，`onDimensions` 在布局后报告尺寸变化，例如窗口变窄、文字换行后总高度发生了变化。

```dart
import 'package:core_widgets/cores.dart' show Scroll, ScrollObserver;
import 'package:flutter/widgets.dart';

Widget article(Widget body, ValueChanged<bool> showTop) => ScrollObserver(
  onScroll: (position) => showTop(position.extentBefore > 300),
  onDimensions: (position) => showTop(position.extentBefore > 300),
  child: Scroll.single(child: body),
);
```

如果只需要切换一个“回到顶部”按钮，给按钮单独更新状态，不要在每次滚动时重建整篇文章。嵌套列表各报自己的位置，双轴滚动可通过 `position.axis` 区分方向。

## 该用哪一个？

| 你要显示的内容 | 写法 |
| --- | --- |
| 少量组件，离屏后仍保留状态 | `Scroll(children: …)` |
| 一段完整的内容，短时收缩、长时滚动 | `Scroll.single(child: …)` |
| 长列表、网格、瀑布流 | [Scroll.virtual](./virtual)，用 `builder` 按需创建 |
| 每行很宽，需要横着看 | [TwoAxisScroll.virtual](./two-axis) |
| 长行文字需要编辑 | [Editable](./editor)，关闭自动换行 |
| 很多行、很多列，需要固定表头和列 | [Table](./table)，由表格管理两个方向 |

`Scroll` 和 `Scroll.single` 都会完整布局正文。长列表不要把一万个子项交给 `children`，下一节演示如何[直接打开第 9 万行](./virtual)。

## 在已有项目中接入 {#input}

滚动和 `Div` 使用同一个 [EventEngin](../event/)。单独的 Flutter 应用按事件引擎的说明在入口初始化一次。不要给每一层列表再装一遍事件根，也不用在外面套 `GestureDetector` 来转发拖动。

这里的 `controller` 接收 `ScrollDriver`；`physics` 接收 `ScrollMode`。`.clamp` 到边界停下，`.bounce` 允许拉过边界再回弹，`.locked` 禁止用户滚动但保留代码定位，`.always` 允许短内容接收拖动。默认 iOS 和 macOS 使用回弹，其他平台限制在边界内。

只想隐藏滚动条，传 `scrollbar: const NoScrollbar()`。滚动条不会决定内容能不能滚动。

### 从旧接口迁移

| 原来的写法 | 现在的写法 |
| --- | --- |
| `Scroll.sliver(slivers: …)` | `Scroll.virtual(segments: …)`，标题等普通组件直接放进列表 |
| `SliverList`、`SliverGrid`、`SliverMasonry` | `VirtualList`、`VirtualGrid`、`VirtualMasonry` |
| `SliverPadding(sliver: …)` | `VirtualPadding(child: …)` |
| `ScrollController`、`hasClients` | `ScrollDriver`、`attached`。等 `position.hasDimensions` 再读取可滚动范围 |
| `PageController` | `PageDriver`，仍然按页码定位 |
| `Scrollable.ensureVisible(context)` | `ScrollScope.reveal(context)`，目标必须已挂载。未创建的列表项按[行号定位](./virtual#fixed) |
| `NotificationListener<ScrollNotification>` | `ScrollObserver`，或直接监听自己传入的控制器 |

这些入口只控制本库的滚动区，不会向 Flutter 的 `Scrollable` 转交拖动或惯性。

[Scroll 参数](./api) · [控制器与位置](./driver) · [滚动条](./bars) · [刷新、接力与分页](./more)
