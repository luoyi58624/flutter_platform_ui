# 滚动宿主与共用策略

`Scroll` 的三种构造共用 Flutter 的 `Scrollable`。单个正文用 `Scroll.single`，多个常驻子项用 `Scroll`，长列表、网格或固定头部用 `Scroll.sliver`。三种构造都支持 `scrollbar`、`refresher` 和 `onRefresh`。

例如，在弹窗里限制正文的最大高度。父级允许收缩时，短内容只占实际高度，内容加上内边距超过 320 才需要滚动：

```dart
Div(
  style: const Style(maxHeight: 320),
  child: Scroll.single(
    padding: const EdgeInsets.all(16),
    child: Column(mainAxisSize: .min, children: fields),
  ),
)
```

`Scroll.single` 解除正文的主轴约束，保留交叉轴约束。父级指定固定尺寸时，视口仍服从该尺寸。纵向滚动时不要在正文的 `Column` 中用 `Expanded` 分配剩余高度，因为正文没有有限的高度上限。横向滚动则设置 `scrollDirection: Axis.horizontal`。

## 平台预设

只导入 `package:core_widgets/cores.dart` 即可。没有 `ComponentProvider` 时，`Scroll` 也会使用 `const Components()` 的平台滚动条；传入 `onRefresh` 就启用下拉刷新：

```dart
Scroll(onRefresh: reload, children: rows)
```

`Components` 按当前列表的滚动行为选择实现。`M2Components` 直接继承这些默认值。要关闭子树中的某一项，可覆写 `scrollbarBuilder` 或 `refresherBuilder` 返回 null，再通过 `ComponentProvider` 注入。

| 平台 | 滚动条 | 下拉刷新器 |
| --- | --- | --- |
| Android、Fuchsia | `AndroidScrollbar`，只显示进度 | `AndroidRefresher`，悬浮在正文上方 |
| iOS | `IosScrollbar`，可拖动，轨道点击交给正文 | `IosRefresher`，正文让位 |
| Windows、macOS、Linux | `DesktopScrollbar`，悬停轨道显示，悬停滑块加深，按下轨道定位后可继续拖动 | `IosRefresher`，正文让位 |

只有同时提供 `onRefresh` 和刷新器才启用刷新。单个列表显式传入的 `refresher` 优先，否则读取 `ComponentProvider.of(context).refresherBuilder`。构建器可通过 `Scrollable.of(context)` 读取本层滚动位置。

需要主动刷新时，将 `RefreshController` 传给 `refreshController`。控制器只转发 `show()` 和 `close()`，任务与动画由列表持有。刷新期间更换控制器不会重启任务，新控制器调用 `show()` 会得到同一个 Future。

## 滚动条

`scrollbar` 和 `refresher` 一样是列表的配置，不需要额外包裹 Widget 或创建控制器。下面的例子只依赖 `package:core_widgets/cores.dart`：

```dart
Scroll(
  scrollbar: const Scrollbar(
    alwaysVisible: true,
    thickness: 6,
    activeThickness: 9,
    trackTap: .jump,
  ),
  refresher: const Refresher(),
  onRefresh: reload,
  children: rows,
)
```

- 显式的 `scrollbar` 优先于最近的 `Components.scrollbarBuilder`。单个列表用 `scrollbar: const NoScrollbar()` 关闭。双轴容器与多行编辑器也可指定 `scrollbars: false`。
- 默认滚动或悬停时出现，离开后延迟淡出。设置 `alwaysVisible: true` 后只要有可滚动范围就常驻。设置 `interactive: false` 只显示进度，不拦截正文输入。
- 桌面预设为 `.jump`：按下轨道即让滑块中心对齐指针，可按住继续拖动。6 像素宽的滑块居中显示在 10 像素轨道内，两侧留白也可抓取。显式传入 `const Scrollbar()` 时为 `.page`，按点击方向翻动 80% 视口；`.none` 只允许拖动滑块。拖动不会接力给外层列表或拉出刷新器。
- `ScrollBehavior` 仍控制输入、物理和越界效果；宿主只关闭本层的系统自动滚动条。普通 Flutter 列表不受影响。

## 实现位置

| 路径 | 职责 |
| --- | --- |
| [`index.dart`](index.dart) | 滚动组件的公共导出 |
| [`scroll.dart`](scroll.dart) | `Scroll` 宿主、视口分发与 `RefreshController` |
| [`../component/components.dart`](../component/components.dart) | `Components` 按平台选择默认滚动条和刷新器 |
| [`scrollbar/scrollbar.dart`](scrollbar/scrollbar.dart) | 悬浮滚动条配置、轨道点击方式和禁用策略 |
| [`scrollbar/themed.dart`](scrollbar/themed.dart)、[`android.dart`](scrollbar/android.dart)、[`ios.dart`](scrollbar/ios.dart)、[`desktop.dart`](scrollbar/desktop.dart) | 主题色与三种平台滚动条 |
| [`scrollbar/view.dart`](scrollbar/view.dart)、[`painter.dart`](scrollbar/painter.dart)、[`drag.dart`](scrollbar/drag.dart) | 每轴显隐和指针事件、绘制与命中、滑块拖动活动 |
| [`box/base.dart`](box/base.dart) | 盒视口共用的滚动范围、刷新间隙、裁剪和目标定位 |
| [`box/single.dart`](box/single.dart) | 单正文视口的自适应布局、固有尺寸与绘制偏移 |
| [`box/multi.dart`](box/multi.dart) | 对所有子项进行布局，只绘制与可视窗口相交的子项 |
| [`viewport.dart`](viewport.dart) | 两类视口共用的滚动监听、选区、拖放能力与刷新布局接口 |
| [`sliver/viewport.dart`](sliver/viewport.dart) | 普通和收缩 Sliver 视口 |
| [`refresh/refresher.dart`](refresh/refresher.dart) | `Refresher` 刷新配置、`RefreshSnapshot` 快照及 `RefreshIndicatorStatus` 状态 |
| [`refresh/android.dart`](refresh/android.dart)、[`refresh/ios.dart`](refresh/ios.dart) | 两种平台刷新器 |
| [`refresh/internal.dart`](refresh/internal.dart) | 刷新状态、回位动画、指示器挂载、布局与裁剪 |
| [`position.dart`](position.dart) | 协作链位移分配、惯性过链、滚轮接收者锁 |
| [`internal/drag_relay.dart`](internal/drag_relay.dart) | `Scroll` 与 `PageView` 共用的起手选层、Drag 代理与分页协作链 |
| `nested/` | `NestedScroll`、协作协议与输入来源 |
| [`internal/smooth_pointer_scroll.dart`](internal/smooth_pointer_scroll.dart) | 平滑滚轮动画、连续输入与触控板判定 |
| [`sliver/list.dart`](sliver/list.dart)、[`sliver/grid.dart`](sliver/grid.dart)、[`sliver/masonry.dart`](sliver/masonry.dart) | 列表、网格与瀑布流 |

`Scroll` 通过标准 `ScrollController` 适配器共享真实滚动位置。虚拟列表与网格使用 `SliverList` 和 `SliverGrid`。双轴内容不嵌套两个滚动容器：包内的 `TwoAxisScroll` 让一个视口同时读取横纵两个滚动位置，表格用它按两个方向各自只挂载可见内容，编辑器用 `TwoAxisScroll.sliver` 让纵向 Sliver 按内容宽度排版、横向只平移画面。

`Scroll` 和 `TwoAxisScroll` 的 `viewportDecorator` 在滚动宿主内包装实际视口：位置处于 `Scrollable` 内部，双轴时对应 `TwoDimensionalScrollable`，使用滚动条包装后交给内容的布局约束（悬浮滚动条不占位）。返回的装饰布局应给传入的 `viewport` 有界约束；装饰与正文共用滚轮路由，滚动条仍围绕整个包装结果布局。`TwoAxisScroll.sliver` 的包装处位于横向平移层之外，固定装饰不随正文滚动。

平滑滚轮由滚动位置按平台启用。Windows 客户端和 Windows 上的桌面浏览器使用平滑动画，触控板小步输入和其他平台直接滚动。

通过 `Scroll.physics` 指定滚动物理效果。嵌套滚动时，如果正文已到边界但协作方仍有行程，滚动位置会使用 `ClampingScrollSimulation` 继续向协作方传递惯性。

默认构造的每个轴有界时撑满，无界时按实际内容收缩。子项全量挂载，布局时计入 `padding` 和相邻子项的 `spacing`，每项都带重绘边界和语义索引。仅滚动时不重新布局，绘制、命中和语义只访问与视口相交的子项，前后额外范围均为 0。

只有 `Scroll.sliver` 提供 `shrinkWrap` 和 `scrollCacheExtent`。预布局范围默认在视口前后各增加 250 逻辑像素，也可使用视口倍数。需要自定义重绘边界或语义索引时，在对应的 Sliver 上设置 `addRepaintBoundaries` 和 `addSemanticIndexes`。

默认构造从滚动方向的起点排列正文。刷新器的 `movesContent` 为真时先绘制指示器，再绘制正文，悬浮式指示器则绘制在正文上方。只有 `Scroll.sliver` 提供 `center`、`anchor` 和 `paintOrder`。三种构造都沿用 Flutter `ScrollView` 的键盘、恢复和语义处理，并支持平滑滚轮与嵌套滚动接力。

## 协作方

`NestedScroll` 把一个 `NestedScrollParent` 挂到子树内 `Scroll` 的拖动上：每段位移先过 `onNestedPreScroll`（外到内），正文走不完的余量再过 `onNestedPostScroll`（内到外），松手速度过 `onNestedPreFling`。折叠头用 pre 段，下拉刷新和滑动关闭的面板用 post 段接住贴边余量，并在 pre 段反向收回。

位移按滚动方向计，反向列表与屏幕方向相反。沿固定屏幕方向移动的协作方覆写 `onNestedScrollStartFrom`，从驱动方的滚动位置读取 `axisDirection` 和起手时的贴边状态；默认实现转给 `onNestedScrollStart`。

## 拖动接力

单轴和双轴共用 [ScrollHostInput](internal/input.dart)，只由 `EventEngin` 识别物理拖动。双轴按下时暂停两轴惯性，越过阈值后锁定一个方向，可滚动才认领指针；另一轴立即释放。第二指接棒不重开拖动，仍沿原轴跟手。SDK 宿主保留滚动位置、惯性、键盘与语义，不接收设备拖动；正文和选择句柄仍使用外部配置的设备集合。

一次拖动只属于一层。按起手方向选层：起手的一层在该方向已贴边时，向外交给第一个仍有行程的同轴祖先；整条链都贴边时交给最外层。选定之后途中撞到边界也不换层，释放后的惯性同样留在本层。祖先可以是 `Scroll`、`PageView` 或官方滚动视图，判断只读取滚动位置的范围，不要求祖先的类型。

## 刷新距离

显式传入 `refresher: const Refresher()` 时，指示器悬浮在正文上方。下拉时箭头朝下，达到 72 逻辑像素时翻转朝上，回拉到阈值以内会翻回。松手时仍达到阈值才触发刷新，等待任务期间显示旋转圆弧，结束后自动收起。

[下拉刷新示例](../../../../../../example/lib/src/pages/refresh.dart)只提供 `onRefresh`，复用 `M2Components` 继承的核心平台预设。示例通过当前列表的 `scrollBehavior.dragDevices` 额外允许鼠标拖动，不改变全局滚动配置。

每种 `Refresher` 独立声明触发距离 `triggerExtent`、刷新停靠距离 `refreshingExtent` 和最大拉距 `maxPullExtent`，宿主不根据指示器 Widget 的尺寸推断阈值。第三方指示器可继承 `Refresher` 并覆写 `buildIndicator`，以 `snapshot.progress` 和 `snapshot.status` 驱动视觉。需要正文让位时显式调用 `super(movesContent: true)`。

`movesContent` 决定指示器的位置。内容让位时，指示器画在间隙里，回位由宿主的弹簧驱动。悬浮时，指示器盖在内容之上，停靠与收起由宿主按固定补间驱动。需要展示完成态时覆写 `finishDelay`。省略 `onRefresh` 时不会挂载刷新器。

iOS 默认触发距离为 60 逻辑像素：顶部间距 16、指示器半径 14，中心位于 30，露出 60 的间隙时正好居中；此时进度达到 1 并进入待释放状态，松手后才刷新，回拉到阈值以内再松手则取消。刷新停靠距离仍为 60，默认最大拉距保持 250；显式指定触发距离时沿用原有的 2.5 倍最大拉距。Android 与自定义指示器保持各自的距离规则。

# 列表、网格、瀑布流与导航头 Sliver

从 `package:core_widgets/cores.dart` 导入 `SliverList`、`SliverGrid`、`SliverMasonry`。把这些组件放入 `Scroll.sliver` 或官方 `CustomScrollView.slivers`，可与其他 Sliver 混排。方向、反向、滚动物理和缓存范围由外层滚动容器配置，内边距使用 `SliverPadding`。

## 三种布局 × 三种生命周期

| 构造 | 子项生命周期 | 适用 |
| --- | --- | --- |
| 默认 `children` | 一次挂载全部，状态常驻；内容没有变化时滚动不调用任何 `child.layout` | 文档、设置页、需要跨段选择或 `ensureVisible` 的内容 |
| `.builder` | 只构建缓存窗口，离开后销毁；支持官方 KeepAlive 与 `findChildIndexCallback` | 一般长列表 |
| `.recycler` | 同类型子树换绑，保留 Element、State、RenderObject | 结构固定、滚动频繁的长列表 |
| List 的 `.separated` | 与 builder 相同 | 分隔符自然测量，末项后无分隔符，语义序号不计分隔符 |

所有构造都按内容自然测量，不要求 `itemExtent`。`addRepaintBoundaries`、`addSemanticIndexes` 默认开启；只有 builder、separated 提供 `addAutomaticKeepAlives`（子项提出请求时才保活）。

```dart
Scroll.sliver(
  slivers: [
    SliverList.builder(
      itemCount: records.length,
      spacing: 12,
      itemBuilder: (context, index) => Text(records[index].title),
    ),
  ],
);
```

### 列表

| 参数 | 行为 |
| --- | --- |
| `spacing` | 相邻条目的主轴间距，默认 0；`.separated` 由分隔符尺寸决定 |
| `center` | 自然尺寸较窄的条目沿交叉轴居中 |
| `stretch` | 撑满交叉轴；`children` 构造默认 false，其余默认 true |
| `controller` | 仅 `.recycler`：`SliverRecyclerController` 按序号定位、通知条目增删 |

`jumpToIndex` 不预先构建途经条目：下一次布局先实测目标，再用官方偏移修正一次移动视口。`notifyItemsInserted` / `notifyItemsRemoved` 让视口内首个条目的序号随之移动，正文不被插在上方的内容推走。

### 网格

列数四选一：

| 参数 | 列数 |
| --- | --- |
| `crossAxisCount` | 固定数量；横向滚动时为行数 |
| `itemWidth` | 预估格宽：`max(1, floor(可用宽度 / itemWidth))`，再扣除间距均分。可用宽度 400、itemWidth 150、列间距 10 时排 2 列、每格宽 195 |
| `minCrossAxisExtent` | 单格不小于该值的前提下排尽量多的列 |
| `maxCrossAxisExtent` | 单格不超过该值的前提下排尽量少的列 |

格的主轴尺寸：

| 参数 | 行为 |
| --- | --- |
| 都不指定 | 自然测量，每行以最高条目定行高 |
| `mainAxisExtent` | 固定主轴尺寸：纵向为格高，横向为格宽 |
| `aspectRatio` | 物理宽/高；未指定 `mainAxisExtent` 时由格宽推导格高 |

指定 `mainAxisExtent` 或 `aspectRatio` 后位置是纯算术：无需探测前置条目或保存逐项尺寸索引，可见子项仍在固定约束下正常布局。远跳和追加分页不需要通过补测修正几何；提供 `itemType` 时仍会记录类型序列。横向滚动的 `itemWidth` 先按 `aspectRatio` 换算成格高，再按可用高度取行数。

`spacing` 同时设置主轴和交叉轴间距，默认 0；`mainAxisSpacing`、`crossAxisSpacing` 单独指定时优先，包括显式传入 0。

```dart
SliverGrid.builder(
  itemCount: photos.length,
  itemWidth: 150,
  aspectRatio: 1,
  spacing: 6,
  itemBuilder: (context, index) => Photo(photos[index]),
);
```

### 瀑布流

列数与间距参数同网格（没有固定格尺寸）。向下把新条目放入当前最短列，向上补测时沿各列已有内容向前排布，保持当前可见卡片的列与相对位置。未知区域远跳按尺寸索引定位目标区段，只建立附近的几何和 Widget，不要求业务提供条目高度。

缓存区提前触及顶部不会重排可见内容；实际到达内容起点时，按已测尺寸归齐列头。已测条目自身尺寸变化仍会推移同列后继，宽度或列数变化则重新测量。

## 自然尺寸与锚点

- 未测条目使用同类型（`itemType`）首个实测值作估值，后续实测修正总长度。
- 缓存窗口内、视口上方的条目尺寸变化时，按视口内首个条目保持正文位置，通过 `scrollOffsetCorrection` 修正滚动偏移。`children` 构造没有这一锚定，总长度变化按官方机制重新协商范围。
- 条目数、轴向、交叉轴尺寸、类型序列或布局参数变化时重新测量；父级重建但这些都没变时保留实测尺寸和瀑布流的列分配。

## recycler 的接法

`itemBuilder` 只创建一次槽位的固定结构，换绑通过同一个 `ValueListenable<int>` 通知新序号：

```dart
SliverList.recycler(
  itemCount: records.length,
  itemBuilder: (context, index) => ValueListenableBuilder<int>(
    valueListenable: index,
    builder: (context, value, child) => Text(records[value].title),
  ),
);
```

- 动态区域放在监听范围内，固定内容放在外面或经 `child` 传入。不要把整张卡片放进 index 的监听，也不要用随记录变化的 Key 标识可复用卡片：前者仍会重建整棵业务树，后者直接卸载旧子树。
- 父级刷新配置（包括只改条目数）时，每个活跃条目都会重新调用 `itemBuilder`，index 也会通知；此时 `value` 可能不变但对应记录已变，监听方收到通知就重新读取记录。条目外层的停放状态和焦点包装原样保留，不随父级刷新逐层更新。
- 回收容器不干预子组件的状态过渡，换绑后的属性更新遵循组件自身的动画行为。
- 事件回调在触发时读取 `index.value`；输入内容、展开状态和异步任务按业务记录保存。
- `itemType` 区分不能互换结构的类型；`maxRecycledItems` 限制所有类型合计的空闲槽位，不含当前缓存窗口。
- 把稳定的 `ValueListenable` 直接作为 `Div.child`，纯文本换绑不经过 Widget 更新。

## 文件分工

[`sliver/`](sliver) 下的列表、网格与瀑布流各自保存组件声明与布局实现。三种组件在 [`sliver/internal/`](sliver/internal) 下共用渲染和条目复用设施，文档选区也通过共享渲染器追踪条目。

| 路径 | 职责 |
| --- | --- |
| `sliver/list.dart` | 一维排列算法 |
| `sliver/grid.dart` | 自然行高与固定格尺寸算法 |
| `sliver/masonry.dart` | 最短列放置算法 |
| `sliver/internal/layout.dart` | `SliverLayout` 布局算法接口、`SliverLayoutSpec` 规格值对象、`SliverTracks` 列数解析 |
| `sliver/internal/extent_index.dart` | 实测尺寸、类型估值、前缀和与偏移反查 |
| `sliver/internal/render.dart` | `RenderNaturalSliver`：统一布局循环、锚点、定位、绘制、命中、语义 |
| `sliver/internal/child_source.dart` | `SliverChildSource`：渲染器取子项的接口 |
| `sliver/internal/eager.dart`、`builder.dart`、`recycler.dart` | 三种生命周期各自的 Widget 基类与 Element |
| `sliver/internal/slots.dart` | builder 与 recycler 共用的槽位登记 |
| `sliver/internal/controller.dart` | `SliverRecyclerController` 直接驱动列表的渲染器 |

布局算法只管几何，不认识 Element；子项来源只管子项怎么来、怎么走，不认识几何。新增一种布局只需实现 `SliverLayout`，三种生命周期自动可用。

从 `package:core_widgets/cores.dart` 导入 `SliverList`、`SliverGrid`、`SliverMasonry` 和 `SliverRecyclerController`。

相关测试分为[公开 Sliver 组件测试](../../../../test/src/cores/scroll/sliver/)和[共享实现测试](../../../../test/src/cores/scroll/sliver/internal/)。
