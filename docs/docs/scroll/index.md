# Scroll 滚动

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

用 Top 和 End 控制位置，再手动滚动。

<flutter-preview name="scrollPosition">

::: code-group

<<< @/../lib/examples/scroll/position.dart#usage [Usage]

<<< @/../lib/examples/scroll/position.dart#actions [Jump and animate]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/position.dart [Full example]

:::

</flutter-preview>

### 监听内容尺寸与滚动位置

超过 300 像素时显示回到顶部按钮。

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
    show Scroll, ScrollDriver, ScrollObserver, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart'
    show HookWidget, useEffect, useMemoized, useState;

/// Check the offset after scrolling and after a resize.
class const Article({
  super.key,
  required final Widget child,
  required final double threshold,
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final driver = useMemoized(ScrollDriver.new);
    useEffect(() => driver.dispose, [driver]);
    final showTop = useState(false);

    return Stack(
      alignment: .bottomRight,
      children: [
        ScrollObserver(
          onScroll: (p) => showTop.value = p.extentBefore > threshold,
          onDimensions: (p) => showTop.value = p.extentBefore > threshold,
          child: Scroll.single(controller: driver, child: child),
        ),
        if (showTop.value)
          Button(onTap: (_) => driver.jumpTo(0), child: 'Back to top'),
      ],
    );
  }
}
```

:::

## 选择视口 {#input}

[长列表与网格](./virtual) · [双轴滚动](./two-axis) · [多行编辑器](./editor) · [固定表头](./table) · [刷新与翻页](./more)
