# Scroll 滚动

`Scroll(children: …)` 可以混排普通组件和虚拟段。普通项一次布局全部，只绘制与视口相交的部分。`spacing` 只加在相邻成员之间，列表内部的行间距由各段自己定义。单个组件写成 `children: [body]`，空列表写成 `children: []`。

紧约束下视口服从父级；松约束下短内容自然收缩。普通项可以放在高度不限的纵向容器中；`VirtualList.builder`、按需网格和瀑布流需要有限的主轴窗口，用 `SizedBox` 或 `Expanded` 给出窗口，不会自动退化为全量构建。

## 约束与拖动

| scrollAxis | 普通项宽度上限 | 普通项高度上限 | 正文拖动 |
| --- | --- | --- | --- |
| `.vertical`（默认） | 可用宽度；`overflowX: true` 时不限 | 不限 | 纵向 |
| `.horizontal` | 不限 | 可用高度；`overflowY: true` 时不限 | 横向 |
| `null` | 不限 | 不限 | 横纵同时移动，内容仍纵向排列 |

行程取决于内容和视口的实际尺寸。比如 300 × 500 的视口里放 500 × 1000 的内容，开启 `overflowX` 后横向可移 200、纵向可移 500；正文依然只响应纵拖。放开对应上限后，子项不能再用 `double.infinity` 撑满这一维。

### 内容内边距

整页留白直接用 `Scroll.padding`。下面的列表向上滚动 16 像素后，标题就能贴到视口上沿；滚到底时，最后一项下方留出 16 像素。视口和滚动条仍占满可用高度。

```dart
Scroll(
  padding: const .all(16),
  spacing: 12,
  children: [title, body],
)
```

只给某一项留白时，普通组件用 `Padding`，虚拟段用 `VirtualPadding`。只有需要固定侧栏等不随正文滚动的区域时，才用 `builder` 组合视口。用外层 `Padding` 包住视口会缩小裁剪区域，正文滚动时也无法进入那段留白。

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

切换 2 lines 和 16 lines，短文按内容收缩，长文在限定高度内滚动。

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

`ScrollObserver` 只观察下一层滚动区，不接收内嵌列表的事件。`onScroll` 和 `onDimensions` 都接收滚动状态和发生变化的轴。下面只检查主轴，滚过 300 像素后显示回到顶部按钮。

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
    show Scroll, ScrollState, ScrollObserver, Stack;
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

    void update(ScrollState state, Axis axis) {
      if (axis == state.axis) showTop.value = state.extentBefore > threshold;
    }

    return Stack(
      alignment: .bottomRight,
      children: [
        ScrollObserver(
          onScroll: update,
          onDimensions: update,
          child: Scroll(key: key, children: [child]),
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

[长列表与网格](./virtual) · [溢出与二维拖动](./two-axis) · [多行编辑器](./editor) · [固定表头](./table) · [刷新与翻页](./more)
