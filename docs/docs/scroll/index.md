# Scroll 滚动

根据谁负责布局选择构造。三个入口使用同一个 `ScrollState` 控制位置、处理输入和恢复进度。

| 需要 | 写法 | 谁负责布局 |
| --- | --- | --- |
| 多个普通组件、长列表或混排 | `Scroll(children: [title, list])` | 默认视口排列各项，虚拟段只挂载需要的窗口 |
| [单块正文](#single)，例如一段文字或一张宽图 | `Scroll.single(child: body)` | 直接测量一个普通盒子，无需段目录 |
| [自定义视口](./viewport)，例如自行选行列的画布 | `Scroll.viewport(viewportBuilder: buildBoard)` | 自定义布局报告完整尺寸并按偏移绘制 |

默认构造的 `children` 可以是空列表，也可以只有一项。它不会根据数量切换布局。普通项一次布局全部，只绘制与视口相交的部分。`spacing` 只加在相邻成员之间，列表内部的行间距由各段自己定义。只有一个 `VirtualList` 时也用默认构造。

紧约束下视口服从父级；松约束下短内容自然收缩。普通项可以放在高度不限的纵向容器中；`VirtualList.builder`、按需网格和瀑布流需要有限的主轴窗口，用 `SizedBox` 或 `Expanded` 给出窗口，不会自动退化为全量构建。

## 约束与拖动

| scrollAxis | 普通项宽度上限 | 普通项高度上限 | 正文拖动 |
| --- | --- | --- | --- |
| `.vertical`（默认） | 可用宽度；`overflowX: true` 时不限 | 不限 | 纵向 |
| `.horizontal` | 不限 | 可用高度；`overflowY: true` 时不限 | 横向 |
| `null` | 不限 | 不限 | 横纵同时移动，内容仍纵向排列 |

行程取决于内容和视口的实际尺寸。比如 300 × 500 的视口里放 500 × 1000 的内容，开启 `overflowX` 后横向可移 200、纵向可移 500；正文依然只响应纵拖。放开对应上限后，子项不能再用 `double.infinity` 撑满这一维。

### 内容内边距

默认构造和 `Scroll.single` 都支持随内容移动的 `padding`。下面的列表向上滚动 16 像素后，标题就能贴到视口上沿；滚到底时，最后一项下方留出 16 像素。视口和滚动条仍占满可用高度。

```dart
Scroll(
  padding: const .all(16),
  spacing: 12,
  children: [title, body],
)
```

只给某一项留白时，普通组件用 `Padding`，虚拟列表、网格或瀑布流直接设置段自身的 `padding`。只有需要固定侧栏等不随正文滚动的区域时，才用 `builder` 组合视口。用外层 `Padding` 包住视口会缩小裁剪区域，正文滚动时也无法进入那段留白。

## 纵向与横向

上下拖动行列表，再左右拖动列列表。

<flutter-preview name="scrollBasic" expanded>

::: code-group

<<< @/../lib/examples/scroll/basic.dart#vertical [Usage]

<<< @/../lib/examples/scroll/basic.dart#horizontal [Horizontal]

<<< @/../lib/examples/scroll/basic.dart [Full example]

:::

</flutter-preview>

## 单块内容与最大高度 {#single}

切换 2 lines 和 16 lines，短文按内容收缩，长文在限定高度内滚动。`single` 指一个子项，不是只能滚动一个方向。给宽图开启 `overflowX: true`，或用 `scrollAxis: null` 允许斜拖。

<flutter-preview name="scrollSingle">

::: code-group

<<< @/../lib/examples/scroll/single.dart#body [Usage]

<<< @/../lib/examples/scroll/single.dart [Full example]

:::

</flutter-preview>

## 惯性、拉伸与回弹 {#physics}

在顶部向下拉。对比 Clamp 和 Bounce，再试试滑动中点选一行。

<flutter-preview name="scrollPhysics">

::: code-group

<<< @/../lib/examples/scroll/physics.dart#platforms [Usage]

<<< @/../lib/examples/scroll/physics.dart#implementation [Implementation]

<<< @/../lib/examples/scroll/physics.dart [Full example]

:::

</flutter-preview>

### 组合边界限制与拉伸

```dart
Scroll(
  physics: .clamp,
  overscrollBuilder: StretchEffect.new,
  children: rows,
)
```

### 统一子树内的滚动物理效果

::: code-group

```dart [Usage]
ComponentProvider(
  components: const PageComponents(),
  child: Scroll(
    children: const [Div(child: 'Pull even when the list is short')],
  ),
)
```

```dart [Implementation]
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Allow a bounce even when the content fits.
class PageComponents extends Components {
  const PageComponents();

  @override
  ScrollPhysics scrollPhysics(TargetPlatform platform) =>
      const BounceScrollPhysics(alwaysScrollable: true);
}
```

:::

## 常驻、只读与隐藏滚动条 {#bars}

试着拖动滑块，再切到 Static 和 Hide。滚轮仍可滚动，当前位置也会保留。

<flutter-preview name="scrollBars">

::: code-group

<<< @/../lib/examples/cores/bars.dart#usage [Usage]

<<< @/../lib/examples/cores/bars.dart#implementation [Implementation]

<<< @/../lib/examples/cores/bars.dart [Full example]

:::

</flutter-preview>

## 回到开头，滚到末尾 {#position}

用 Top 和 End 控制位置，再手动滚动。每个 `Scroll` 自己管理滚动状态。父级需要发出命令时持有稳定的 `GlobalKey<ScrollState>`，否则不用传 key。后代用 `Scroll.of(context)` 非订阅读取最近的状态；可能没有滚动祖先时用 `Scroll.maybeOf(context)`。

要显示一个已挂载的目标，可调用 `Scroll.reveal(targetContext)`，从内到外依次滚动。只想移动指定视口时用 `state.ensureVisible(targetContext)`，默认移动到刚好可见。

首次位置依次取 `restorationId` 对应的恢复数据、PageStorage 和 `initialPixels`。`keepOffset: false` 只关闭 PageStorage 的读写。需要同时使用 `PageStorageKey` 和 `GlobalKey` 时，把前者放在外层 `KeyedSubtree`。

<flutter-preview name="scrollPosition">

::: code-group

<<< @/../lib/examples/scroll/position.dart#usage [Usage]

<<< @/../lib/examples/scroll/position.dart#actions [Jump and animate]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/position.dart [Full example]

:::

</flutter-preview>

在正文内部监听主轴偏移，只让数字随滚动更新。主轴尺寸变化可监听 `dimensions`；要判断任一轴是否正在滚动，监听 `isScrolling`。

```dart
Builder(
  builder: (context) => ValueListenableBuilder<double>(
    valueListenable: Scroll.of(context).offsetListenable,
    builder: (_, pixels, _) => Div(child: pixels.toStringAsFixed(1)),
  ),
)
```

### 监听内容尺寸与滚动位置

已知滚动区时，直接订阅 `state.offsetListenable`、`state.offset2DListenable` 或 `state.dimensions`。固定物理轴用 `state.dimensionsListenableOf(.horizontal)`，轴禁用时值为 null，恢复后不需要重订阅。尺寸记录包含 `viewport`、`min` 和 `max`。

祖先可以用 Flutter 的两种通知：`ScrollNotification` 报告活动和位移，`ScrollMetricsNotification` 独立报告尺寸。下例只观察首层纵轴。内嵌视口每层让 `depth` 增加 1，副轴不额外计数。需要调用命令时，可在回调中通过 `Scroll.maybeOf(n.context!)` 取回本库的来源状态；混用 Flutter 列表时还需确认实际来源。布局夹断和锚点校正不是滚动命令，不会伪造 Update。

::: code-group

```dart [Usage]
SizedBox(
  height: 240,
  child: Article(
    threshold: 300,
    child: Div(child: [for (var i = 1; i <= 40; i++) 'Part $i'].join('\n\n')),
  ),
);
```

```dart [Implementation]
import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart'
    show Scroll, ScrollState, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useMemoized, useState;

/// Check the offset after scrolling and after a resize.
class const Article({
  super.key,
  required final Widget child,
  required final double threshold,
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final key = useMemoized(GlobalKey<ScrollState>.new);
    final showTop = useState(false);

    bool update(int depth, ScrollMetrics metrics) {
      if (depth == 0 && metrics.axis == .vertical) {
        showTop.value = metrics.extentBefore > threshold;
      }
      return false;
    }

    return Stack(
      alignment: .bottomRight,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => update(n.depth, n.metrics),
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) =>
                n is ScrollUpdateNotification && update(n.depth, n.metrics),
            child: Scroll.single(key: key, child: child),
          ),
        ),
        if (showTop.value)
          Button(onTap: (_) => key.currentState?.scrollToStart(), child: 'Back to top'),
      ],
    );
  }
}
```

:::

## 选择视口 {#input}

[长列表与网格](./virtual) · [溢出与二维拖动](./two-axis) · [自定义视口](./viewport) · [多行编辑器](./editor) · [固定表头](./table) · [刷新与翻页](./more)
