# 虚拟列表与网格

有 10 万行数据，不必先建 10 万个组件。`Scroll.virtual` 决定屏幕上能看见哪一段，`VirtualList.builder` 只为这段内容和附近的缓存区创建行。

## 等高列表 {#fixed}

每行高 36，视口高 216，刚好显示 6 行。点“第 9 万行”，第 90000 行会直接出现在最上方。

<flutter-preview name="scrollList" expanded>

::: code-group

<<< @/../lib/examples/scroll/list.dart#list [列表]

<<< @/../lib/examples/scroll/list.dart [按行号跳转]

<<< @/../lib/examples/scroll/action.dart [示例按钮]

:::

</flutter-preview>

两个控制器放的位置不同：

| 想去哪里 | 控制器放在哪里 | 调用 |
| --- | --- | --- |
| 距离开头 360 像素 | `Scroll.virtual(controller: driver)` | `driver.jumpTo(360)` |
| 列表中的第 9 万行 | `VirtualList.builder(controller: rows)` | `rows.jumpToIndex(89999)` |

行号从 1 开始，索引从 0 开始。传 `alignment: .5` 可让目标行居中，传 `1` 让它贴近末端。内容长度不够时，视口停在边界。`jumpToIndex` 返回的 `Future<bool>` 在定位帧结束后完成；列表已经卸载时返回 `false`。

**已知行高就写 `itemExtent`**。有 `spacing` 时，第 `i` 行的起点是 `i × (itemExtent + spacing)`，最后一行之后没有额外间距。横向列表的 `itemExtent` 指宽度。

## 不等高的段落 {#variable}

文字可能换行时，去掉 `itemExtent`。这里的标题、笔记列表和结尾放在同一个 `segments` 里，整页一起滚。标题不会固定，第二段也不会盖住第三段。

<flutter-preview name="scrollMixed">

<<< @/../lib/examples/scroll/mixed.dart

</flutter-preview>

- 普通组件可以直接放进 `segments`，适合固定数量的标题和说明。虚拟列表四周需要留白时用 `VirtualPadding`，这样列表能收到正确的可见范围。
- 行高未知时，未出现过的行先用估计值。实际测到不同高度后，列表会修正偏移，尽量保持正在阅读的行不动。此时总高度和滚动条长度可能变化。
- 只需空隙用 `spacing`。要在两行中间画分隔线、日期等组件，用 `VirtualList.separated` 的 `separatorBuilder`；末尾不会多一条线。

### 插入、删除和重新排序 {#changes}

在上方插入新数据时，原来的第 20 行可能变成第 21 行。想继续看到同一条内容，在更新数据的同一轮里告诉列表从哪里开始、增删了几项。

```dart
void prepend(List<String> incoming) {
  setState(() {
    messages.insertAll(0, incoming);
    rows.notifyItemsInserted(0, incoming.length);
  });
}

void remove(int index) {
  setState(() {
    messages.removeAt(index);
    rows.notifyItemsRemoved(index, 1);
  });
}
```

这里的 `rows` 是交给 `VirtualList.builder` 的 `VirtualListController`。通知只负责修正可见位置，数据和 `itemCount` 仍由你更新。

如果是排序，给每行设置稳定的业务 `Key`，再用 `findChildIndexCallback` 返回该 Key 的新索引。数据量大时，在排序后一次性建立 ID 到索引的映射，别让每个可见行都遍历一次全表。分隔列表对应的参数叫 `findItemIndexCallback`。

## 网格与瀑布流 {#grid}

两个布局都分成三列。切换一下：网格每行从同一高度开始；瀑布流保留每块内容自己的高度，把下一块放进最短的列。

<flutter-preview name="scrollTiles">

::: code-group

<<< @/../lib/examples/scroll/tiles.dart#grid [等高网格]

<<< @/../lib/examples/scroll/tiles.dart#masonry [瀑布流]

<<< @/../lib/examples/scroll/tiles.dart [完整示例]

<<< @/../lib/examples/picker.dart [切换按钮]

:::

</flutter-preview>

`crossAxisCount` 固定列数；需要随窗口宽度改变列数时，改用 `itemWidth`、`minCrossAxisExtent` 或 `maxCrossAxisExtent`，四种方式选一种。`spacing` 同时控制行列间距，单独设置 `mainAxisSpacing`、`crossAxisSpacing` 可以覆盖对应方向。

在 `VirtualGrid` 中，`mainAxisExtent` 直接指定行高，`aspectRatio` 根据宽高比计算尺寸。两者都不指定时，每行高度由该行最高的条目决定。高度差大、希望减少留白时再选 `VirtualMasonry`。

## 复用行组件 {#recycle}

普通 `builder` 在离屏很远后会销毁行。若一行的组件很多，创建成本高，而且它的状态可以跟着数据重新绑定，可以试试 `recycler`。

下面的标题只复用标题，正文只复用正文。往下滑，注意每个分组的编号仍然是连续的。

<flutter-preview name="scrollRecycle">

<<< @/../lib/examples/scroll/recycle.dart

</flutter-preview>

`itemBuilder` 收到的 `index` 是 `ValueListenable<int>`。**同一个组件现在可能显示另一行**：只在构建时读一次 `index.value`，换行后文字就不会更新。示例把随行号改变的内容放在 `ValueListenableBuilder` 里，组标题的背景色则不需要跟着重建。

| 构造方式 | 离屏后发生什么 | 适用场景 |
| --- | --- | --- |
| `VirtualList(children: …)` | 子项一直挂载 | 数量有限、需要保留全部子树 |
| `VirtualList.builder` | 超出缓存后释放，申请保活的子树除外 | 大多数长列表，特别是含独立表单状态的行 |
| `VirtualList.recycler` | 可以交给同类型的另一行 | 结构重复、业务状态存放在行组件外的数据展示 |

`itemType` 返回**结构类型**而不是每条记录的唯一 ID。`maxRecycledItems` 只限制空闲池里所有类型合计保留的数量，默认 32；设成 0 仍能在同一帧内复用。复选、输入和异步图片状态要按业务 ID 保存，避免上一行的结果显示在下一行。

## 缓存该设多大？ {#cache}

先用默认的 `scrollCacheExtent: const .pixels(250)`。它是视口前后各 250 个逻辑像素的预算，不是 250 条数据。连续滑动时，缓存窗口可以暂时偏向已经看过的一侧，往回拖时少拆几行。设为 `const .pixels(0)` 将关闭预取；也可以用 `const .viewport(.5)` 表示半屏。

缓存越大，首次布局和常驻内存的成本越高。先分清是创建新行慢，还是绘制慢，再调缓存。查看[仅滑动的实测对照](./performance)或[完整参数](./items)。

## 自己算行的位置 {#extent-index}

用 `VirtualList` 时不用自己维护行高。只有在写自定义视口、需要从像素反查行号时，才用得到 `ExtentIndex`。例如每行预计 40 像素，第一行展开后变成 64：

```dart
import 'package:core_widgets/foundation.dart' show ExtentIndex;

final rows = ExtentIndex(100000, estimate: 40);
rows.measure(0, 64);

final y = rows.prefix(2);       // 第 3 行从 104 开始
final index = rows.indexAt(80); // 像素 80 落在第 2 行，返回 1
```

`prefix` 和 `total` 只累计行高。有行间距时，第 `i` 行的起点是 `rows.prefix(i) + i * spacing`，反查时传 `rows.indexAt(y, spacing: spacing)`。等高时可以直接换算。比如 10 万行里只测过前 100 行，第 100 行之后都按相同高度估算。此时查第 9 万行的起点，只要加上前面累积的高度差，不用遍历中间的行。已有高度差的区间用树状数组记录，更新和反查最坏为 O(log n)。数据总数或行的顺序变了，需要重建索引。
