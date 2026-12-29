# 虚拟列表与网格

## 十万条等高记录 {#fixed}

点 Jump 90k 直达第 90000 行，索引从 0 开始。再点 Row 1 返回开头。

<flutter-preview name="scrollList" expanded>

::: code-group

<<< @/../lib/examples/scroll/list.dart#list [List]

<<< @/../lib/examples/scroll/list.dart [Jump to row]

<<< @/../lib/examples/scroll/action.dart [Button]

:::

</flutter-preview>

## 混排不等高的段落 {#variable}

标题、笔记和结尾共用一个视口。滚动查看自动测量的不等高段落。

<flutter-preview name="scrollMixed">

<<< @/../lib/examples/scroll/mixed.dart

</flutter-preview>

### 插入、删除与定位 {#changes}

滚到列表中段，点 Insert 或 Drop 改动首行，当前笔记保持原位。点 Top 查看最新内容。

<flutter-preview name="scrollChanges">

<<< @/../lib/examples/cores/changes.dart

</flutter-preview>

## 网格与瀑布流 {#grid}

对比 Grid 的等高行和 Masonry 的最短列填充。

<flutter-preview name="scrollTiles">

::: code-group

<<< @/../lib/examples/scroll/tiles.dart#grid [Grid]

<<< @/../lib/examples/scroll/tiles.dart#masonry [Masonry]

<<< @/../lib/examples/scroll/tiles.dart [Full example]

<<< @/../lib/examples/picker.dart [Picker]

:::

</flutter-preview>

## 按类型复用行组件 {#recycle}

往下滚动，观察标题和正文的连续编号。复用时监听索引变化，不要缓存旧行号。

<flutter-preview name="scrollRecycle">

<<< @/../lib/examples/scroll/recycle.dart

</flutter-preview>

## 缓存与性能 {#cache}

[实测列表与网格逐帧耗时](./performance)，对比首次经过和反复滑动。

## 从像素反查行号 {#extent-index}

```dart
import 'package:core_widgets/foundation.dart' show ExtentIndex;

final rows = ExtentIndex(100000, estimate: 40);
rows.measure(0, 64);

final y = rows.prefix(2);       // Row 3 starts at 104
final index = rows.indexAt(80); // Pixel 80 is in row 2 (index 1)
```
