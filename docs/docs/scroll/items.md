<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 虚拟列表与网格

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/foundation.dart';
```

将条目区段放在 `Scroll.virtual(segments: [...])` 里。[列表和网格示例](./virtual) · [按类型复用](./virtual#recycle)。

## VirtualList {#virtuallist}

自然尺寸列表，支持全量常驻、按需构建、复用以及按需分隔符。

::: details 展开 VirtualList 的完整长签名与默认参数
```dart
const VirtualList({
  Key? key,
  required List<Widget> children,
  double? itemExtent,
  double spacing = 0,
  bool center = false,
  bool stretch = false,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualList.builder({
  Key? key,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  ChildIndexGetter? findChildIndexCallback,
  bool addAutomaticKeepAlives = true,
  VirtualListController? controller,
  double? itemExtent,
  double spacing = 0,
  bool center = false,
  bool stretch = true,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualList.recycler({
  Key? key,
  required int itemCount,
  required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
  Object? Function(int)? itemType,
  int maxRecycledItems = 32,
  VirtualListController? controller,
  double? itemExtent,
  double spacing = 0,
  bool center = false,
  bool stretch = true,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualList.separated({
  Key? key,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  required IndexedWidgetBuilder separatorBuilder,
  ChildIndexGetter? findItemIndexCallback,
  bool addAutomaticKeepAlives = true,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `VirtualList(…)` | 一次挂载全部子项，滚动时只绘制可见项。 |
| `VirtualList.builder(…)` | 按需构建。离开缓存区时销毁未请求保活的子树。 |
| `VirtualList.recycler(…)` | 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。 |
| `VirtualList.separated(…)` | 在相邻条目之间插入分隔符，不添加尾部分隔符。 |
| `final double spacing` | 相邻条目的主轴间距，分隔符构造为零。 |
| `final double? itemExtent` | 固定主轴尺寸。提供后可按序号直接定位，省去尺寸索引和首项预估。 |
| `final bool center` | 是否沿交叉轴居中；子项只受交叉轴最大尺寸约束，可以比内容区更窄。 |
| `final bool stretch` | 是否撑满交叉轴；开启后交叉轴没有余量，`center` 不再产生效果。 |
| `RowSpec get spec` | **内部协作** · 传递主轴尺寸、间隔和对齐给虚拟布局器。业务层直接设置构造参数。 |
| `final List<Widget> children` | 常驻子项。按需构建时为空列表。 |
| `final bool addRepaintBoundaries` | 为每个条目建立独立重绘边界。 |
| `final bool addSemanticIndexes` | 向读屏服务提供业务序号，分隔符不占用序号。 |
| `final bool addAutomaticKeepAlives` | 允许 builder 中的子树请求离屏保活。 |
| `final ChildIndexGetter? findChildIndexCallback` | 数据重排时由业务 Key 找回新序号。 |
| `final Object? Function(int)? itemType` | 仅复用相同类型的子树。未提供时所有条目共用一个池。 |
| `final int maxRecycledItems` | 全部类型合计可停放的空闲条目数。设为 0 时仍允许在同帧内复用。 |
| `final VirtualListController? controller` | 按序号定位条目，或在增删数据后保留视口锚点。 |
| `int get itemCount` | 业务条目总数，不含分隔符。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## VirtualListController {#virtuallistcontroller}

驱动按需列表 按序号定位的控制器，可在挂载前创建、随列表更换。 远处条目不需要预先构建：下一次布局先实测目标条目，再在同一帧修正偏移。

| 声明 | 说明 |
| --- | --- |
| `VirtualListController()` | 创建 `VirtualListController`。 |
| `bool get isAttached` | 是否已关联到正在显示的列表。 |
| `Future<bool> jumpToIndex(int index, {double alignment = 0})` | 将 `index` 对齐到视口的 `alignment` 位置：0 顶端、0.5 居中、1 底端。 完成定位的那一帧布局结束后返回 true；未挂载、列表为空或期间列表被移除时返回 false。 内容不足以滚到目标位置时停在可滚动范围的边界。 |
| `void notifyItemsInserted(int index, int count)` | 通知 `index` 处插入了 `count` 个条目。 下一次布局把视口内首个条目的序号随之后移，正文保持原位，不被插在上方的内容推走。 |
| `void notifyItemsRemoved(int index, int count)` | 通知从 `index` 起移除了 `count` 个条目。 下一次布局把视口内首个条目的序号随之前移；它本身被移除时由紧随其后的条目接替原位置。 |
| `void cancel()` | 撤销尚未执行的定位，等待中的 `jumpToIndex` 返回 false。 |

## VirtualGrid {#virtualgrid}

自然尺寸网格：默认每行以最高条目确定行高，指定 `mainAxisExtent` 或 `aspectRatio` 后改为固定格尺寸。 列数四选一：`crossAxisCount` 固定数量，`itemWidth`、`minCrossAxisExtent`、 `maxCrossAxisExtent` 按可用宽度自适应。

::: details 展开 VirtualGrid 的完整长签名与默认参数
```dart
const VirtualGrid({
  Key? key,
  required List<Widget> children,
  int? crossAxisCount,
  double? itemWidth,
  double? minCrossAxisExtent,
  double? maxCrossAxisExtent,
  double? mainAxisExtent,
  double? aspectRatio,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualGrid.builder({
  Key? key,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  ChildIndexGetter? findChildIndexCallback,
  bool addAutomaticKeepAlives = true,
  int? crossAxisCount,
  double? itemWidth,
  double? minCrossAxisExtent,
  double? maxCrossAxisExtent,
  double? mainAxisExtent,
  double? aspectRatio,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualGrid.recycler({
  Key? key,
  required int itemCount,
  required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
  Object? Function(int)? itemType,
  int maxRecycledItems = 32,
  int? crossAxisCount,
  double? itemWidth,
  double? minCrossAxisExtent,
  double? maxCrossAxisExtent,
  double? mainAxisExtent,
  double? aspectRatio,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `VirtualGrid(…)` | 一次挂载全部子项，滚动时只绘制可见项。 |
| `VirtualGrid.builder(…)` | 按需构建。离开缓存区时销毁未请求保活的子树。 |
| `VirtualGrid.recycler(…)` | 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。 |
| `final int? crossAxisCount` | 固定的交叉轴格数：纵向为列数，横向为行数。 |
| `final double? itemWidth` | 预估格宽：按可用宽度向下取列数，再扣除间距均分剩余空间，容器变窄时至少保留一列。 例如可用宽度 400、itemWidth 为 150 时排 2 列，无间距时每格宽 200。 横向滚动时先按 `aspectRatio` 换算成格高，再按可用高度取行数。 |
| `final double? minCrossAxisExtent` | 自适应列数时单格交叉轴尺寸的下限：在不小于它的前提下排尽量多的列。 |
| `final double? maxCrossAxisExtent` | 自适应列数时单格交叉轴尺寸的上限：在不超过它的前提下排尽量少的列。 |
| `final double? mainAxisExtent` | 固定主轴格尺寸：纵向为格高，横向为格宽；指定后条目不再按内容测量。 |
| `final double? aspectRatio` | 格子的物理宽高比，仅未指定 `mainAxisExtent` 时用于推导主轴尺寸；两者都省略时按内容自然测量。 |
| `final double mainAxisSpacing` | 主轴上相邻行的间距，未指定时取构造参数 spacing，再缺省为零。 |
| `final double crossAxisSpacing` | 相邻列的间距，未指定时取构造参数 spacing，再缺省为零。 |
| `RowSpec get spec` | **内部协作** · 传递行列尺寸、比例和间距给虚拟布局器。业务层直接设置构造参数。 |
| `final List<Widget> children` | 常驻子项。按需构建时为空列表。 |
| `final bool addRepaintBoundaries` | 为每个条目建立独立重绘边界。 |
| `final bool addSemanticIndexes` | 向读屏服务提供业务序号，分隔符不占用序号。 |
| `final bool addAutomaticKeepAlives` | 允许 builder 中的子树请求离屏保活。 |
| `final ChildIndexGetter? findChildIndexCallback` | 数据重排时由业务 Key 找回新序号。 |
| `final Object? Function(int)? itemType` | 仅复用相同类型的子树。未提供时所有条目共用一个池。 |
| `final int maxRecycledItems` | 全部类型合计可停放的空闲条目数。设为 0 时仍允许在同帧内复用。 |
| `final VirtualListController? controller` | 按序号定位条目，或在增删数据后保留视口锚点。 |
| `int get itemCount` | 业务条目总数，不含分隔符。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## VirtualMasonry {#virtualmasonry}

沿最短列排列自然尺寸条目的瀑布流。 列数四选一：`crossAxisCount` 固定数量，`itemWidth`、`minCrossAxisExtent`、 `maxCrossAxisExtent` 按可用宽度自适应。

::: details 展开 VirtualMasonry 的完整长签名与默认参数
```dart
const VirtualMasonry({
  Key? key,
  required List<Widget> children,
  int? crossAxisCount,
  double? itemWidth,
  double? minCrossAxisExtent,
  double? maxCrossAxisExtent,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualMasonry.builder({
  Key? key,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  ChildIndexGetter? findChildIndexCallback,
  bool addAutomaticKeepAlives = true,
  int? crossAxisCount,
  double? itemWidth,
  double? minCrossAxisExtent,
  double? maxCrossAxisExtent,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})

const VirtualMasonry.recycler({
  Key? key,
  required int itemCount,
  required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
  Object? Function(int)? itemType,
  int maxRecycledItems = 32,
  int? crossAxisCount,
  double? itemWidth,
  double? minCrossAxisExtent,
  double? maxCrossAxisExtent,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,
  bool addRepaintBoundaries = true,
  bool addSemanticIndexes = true,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `VirtualMasonry(…)` | 一次挂载全部子项，滚动时只绘制可见项。 |
| `VirtualMasonry.builder(…)` | 按需构建。离开缓存区时销毁未请求保活的子树。 |
| `VirtualMasonry.recycler(…)` | 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。 |
| `final int? crossAxisCount` | 固定的交叉轴格数：纵向为列数，横向为行数。 |
| `final double? itemWidth` | 预估格宽：按可用宽度向下取列数，再扣除间距均分剩余空间，容器变窄时至少保留一列。 例如可用宽度 400、itemWidth 为 150 时排 2 列，无间距时每格宽 200。 横向滚动时作为预估格高按可用高度取行数。 |
| `final double? minCrossAxisExtent` | 自适应列数时单格交叉轴尺寸的下限：在不小于它的前提下排尽量多的列。 |
| `final double? maxCrossAxisExtent` | 自适应列数时单格交叉轴尺寸的上限：在不超过它的前提下排尽量少的列。 |
| `final double mainAxisSpacing` | 主轴上相邻条目的间距，未指定时取构造参数 spacing，再缺省为零。 |
| `final double crossAxisSpacing` | 相邻列的间距，未指定时取构造参数 spacing，再缺省为零。 |
| `VirtualLayoutSpec get spec` | **内部协作** · 传递列宽、列数和间距给虚拟布局器。业务层直接设置构造参数。 |
| `final List<Widget> children` | 常驻子项。按需构建时为空列表。 |
| `final bool addRepaintBoundaries` | 为每个条目建立独立重绘边界。 |
| `final bool addSemanticIndexes` | 向读屏服务提供业务序号，分隔符不占用序号。 |
| `final bool addAutomaticKeepAlives` | 允许 builder 中的子树请求离屏保活。 |
| `final ChildIndexGetter? findChildIndexCallback` | 数据重排时由业务 Key 找回新序号。 |
| `final Object? Function(int)? itemType` | 仅复用相同类型的子树。未提供时所有条目共用一个池。 |
| `final int maxRecycledItems` | 全部类型合计可停放的空闲条目数。设为 0 时仍允许在同帧内复用。 |
| `final VirtualListController? controller` | 按序号定位条目，或在增删数据后保留视口锚点。 |
| `int get itemCount` | 业务条目总数，不含分隔符。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## VirtualPadding {#virtualpadding}

虚拟区段周围的留白。与普通 Padding 不同，留白会参与窗口位置计算。

继承 `flutter.SingleChildRenderObjectWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 VirtualPadding 的完整长签名与默认参数
```dart
const VirtualPadding.listen({
  Key? key,
  required ValueListenable<EdgeInsets> listenable,
  required Widget? child,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `const VirtualPadding({Key? key, required EdgeInsetsGeometry padding, required Widget? child})` | 创建 `VirtualPadding`。 |
| `VirtualPadding.listen(…)` | 从布局层读取留白，例如编辑器的首尾空隙，不必因此重新构建行。 |
| `final EdgeInsetsGeometry padding` | 静态内边距，随正文一起移动。listen 构造使用监听值而不是此字段。 |
| `final ValueListenable<EdgeInsets>? listenable` | 动态内边距来源。变更时只更新布局，未传入时使用 padding。 |
| `RenderObject createRenderObject(BuildContext context)` | 创建渲染盒并绑定当前 Element。 |
| `void updateRenderObject(BuildContext context, RenderObject renderObject)` | 把新的声明同步到现有渲染盒。 |

## VirtualPaintOrder {#virtualpaintorder}

多区段重叠时，决定绘制顺序与相反的命中顺序。

| 声明 | 说明 |
| --- | --- |
| `static const VirtualPaintOrder firstIsTop` | 重叠时靠前的区段盖在上面，先接收命中。 |
| `static const VirtualPaintOrder lastIsTop` | 重叠时靠后的区段盖在上面，先接收命中。 |
| `static const List<VirtualPaintOrder> values` | 按声明顺序列出全部枚举值。 |

## ExtentIndex {#extentindex}

基准高度 + 例外项的稀疏树状数组。索引只取决于测过的尺寸，不读取业务类型。 首个非零条目给出估值；全部等高时不分配逐项数据，位置与序号可以直接换算。 非等高时更新、前缀和及逆查询都是 O(log n)，不对前缀反复做二分。

| 声明 | 说明 |
| --- | --- |
| `ExtentIndex(int length, {double? estimate})` | 为 length 项建立尺寸索引。可通过 estimate 提供未测项的默认尺寸。 未指定时先按 100 估计，测出首个正值后以它作为基准。 |
| `final int length` | 数据总量，只决定寻址边界，不按长度分配数组。 |
| `double get total` | 只包含条目，不含额外间距的总长度。 |
| `double extentAt(int i)` | 已测条目返回实际尺寸，未测时取当前估值。 |
| `double prefix(int end)` | 前 end 项的累计尺寸，不含下标为 end 的条目。 |
| `int indexAt(double offset, {double spacing = 0, bool preferFirst = false})` | 从像素 offset 反查序号。spacing 是相邻项间距，间距计入前一项。 连续零高项位于同一起点时，preferFirst 取首个，否则取最后一个。 超出范围时取最近的端点；空集合和起点返回 0。 |
| `bool measure(int index, double extent)` | 用实测的非负尺寸 extent 更新第 index 项。返回尺寸或估值是否改变。 |
