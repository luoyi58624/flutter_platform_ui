# Scroll 滚动

给一组内容限定高度，放进 `Scroll`，放不下的部分就能上下滚动。把 `scrollDirection` 改成 `.horizontal`，就能左右滚动。

试试下面两组色块：**蓝色上下滚，绿色左右滚**。触屏直接拖动；鼠标在绿色区域按住 Shift 再滚动滚轮。

<flutter-preview name="scrollBasic" expanded>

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

## 惯性、拉伸与回弹 {#physics}

在两边的**第一行按住往下拉**，再松手。左边第一行贴着顶部，画面会拉长再恢复；右边整列会被拉下来，松手后弹回去。再往上甩一次，试着在列表减速时点一行，点中的行会显示「已选」。桌面上用鼠标按住拖，滚轮不会触发这两种触边效果。

<flutter-preview name="scrollPhysics">

::: code-group

<<< @/../lib/examples/scroll/physics.dart#platforms [选择物理实现]

<<< @/../lib/examples/scroll/physics.dart#scroll [应用到列表]

<<< @/../lib/examples/scroll/physics.dart [完整示例]

:::

</flutter-preview>

**快速滑动时，按一下只停列表；慢下来后，一次轻点就能选中那一行。** 按住接着拖会取消点击。拉伸或回弹接近归位时也能直接点，不必等动画完全结束。

**能点中不等于按下就变色。** 在上面的列表里试试用手指快速起滑，再按住一行不动。能拖动的视口会自动推迟子项的 [`Style.onTap` 反馈](../event/input#press)，不需要逐行配置。轻点时不用等满 100 毫秒。

`interactionVelocity` 是允许交互的最大惯性速度，默认 **240 逻辑像素/秒**。例如 `const ClampScrollPhysics(interactionVelocity: 400)` 允许更早点中控件；设为 `0` 则要等惯性、回弹或拉伸完全结束。这个参数不改变滚动距离和停止时间。手势触发的分页吸附仍会拦截点击；滚轮、触控板和 `animateTo` 的交互规则不变。

不传 `physics` 时，普通列表、虚拟列表、双轴视口和分页都用最近的 `Components.scrollPhysics(platform)`。编辑器单独覆盖时，参数叫 `scrollPhysics`。

| 默认平台 | 使用的实现 | 滑到边缘时 |
| --- | --- | --- |
| Android、Fuchsia | `ClampScrollPhysics()` | 偏移停在边界，拖动或惯性撞边会拉伸画面 |
| iOS、Windows、Linux | `BounceScrollPhysics()` | 可以拉过边界。趁回弹没结束反向快甩，能直接滑回列表 |
| macOS | `BounceScrollPhysics(fast: true)` | 同样回弹，松手后减速更快 |

**只改一个列表**，给它传 `physics`。例如 `const ClampScrollPhysics(stopVelocity: 20)` 会比默认值更早停下。硬边界惯性降到 60 逻辑像素/秒后才进入缓停阶段，`stopVelocity` 默认是 1。

**只换触边效果**，改 `overscrollBuilder`，不用改惯性。下面直接把 Flutter 官方 `StretchEffect` 的构造函数交给列表，这也是默认写法。

```dart
Scroll(
  physics: .clamp,
  overscrollBuilder: StretchEffect.new,
  children: rows,
)
```

自己的 Widget 接收三个命名参数：`axis`、`stretchStrength` 和 `child`。强度为零时显示原内容，正值向下或向右，负值向上或向左。只有正文和刷新器都没用完的位移才会产生拉伸。iOS 直接移动正文，不再叠加这个效果。

**让整个页面使用同一种手感**，在页面外包一层 `ComponentProvider`。下面的预设让短列表也能下拉回弹，不用为了这件事开启键盘主滚动区。

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

class PageComponents extends Components {
  const PageComponents();

  @override
  ScrollPhysics scrollPhysics(TargetPlatform platform) =>
      const BounceScrollPhysics(alwaysScrollable: true);
}

Widget page(Widget child) => ComponentProvider(
  components: const PageComponents(),
  child: child,
);
```

页面内所有硬边界列表都不需要效果时，覆写 `Components.overscrollBuilder` 并返回 `null`。单个列表仍可传入自己的构造函数。

内置的两种物理都支持 `allowUserScrolling: false`。这会关闭用户滑动，但仍可以用控制器定位。[查看物理接口与所有参数](./api#scrollphysics)。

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

这里的 `controller` 接收 `ScrollDriver`，`physics` 接收本库的 [ScrollPhysics](./api#scrollphysics)。如果同时直接导入 Flutter 的 `widgets.dart`，请隐藏同名的 `ScrollPhysics` 或用导入前缀区分。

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
