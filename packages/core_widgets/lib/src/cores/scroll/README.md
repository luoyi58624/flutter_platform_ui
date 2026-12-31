# Scroll

从 `package:core_widgets/cores.dart` 导入。可运行的 [普通滚动](../../../../../../docs/docs/scroll/index.md)、[虚拟列表与网格](../../../../../../docs/docs/scroll/virtual.md)、[溢出与二维拖动](../../../../../../docs/docs/scroll/two-axis.md)、[编辑器](../../../../../../docs/docs/scroll/editor.md) 和 [表格](../../../../../../docs/docs/scroll/table.md) 在 docs；这里说明实现和迁移。

| 需要 | 入口 | 何时布局 |
| --- | --- | --- |
| 表单、弹窗等单块正文 | `Scroll.single(child: body)` | 直接测量一个普通盒子，视口在约束内收缩 |
| 常驻的行或列 | `Scroll(children: rows)` | 布局全部，按偏移查找可见区，只画相交项 |
| 长列表、网格或瀑布流 | `Scroll(children: […])` | `builder` 按需创建，`recycler` 复用同类子树，`children` 全部常驻 |
| 不换行编辑器等宽内容 | `Scroll(overflowX: true, children: rows)` | 纵向正文，横向行程按内容宽度计算 |
| 可斜拖的单块面板 | `Scroll.single(scrollAxis: null, child: panel)` | 正文同时消费 x、y |
| 自行选行列的表格、画布 | `Scroll.viewport(viewportBuilder: buildBody)` | 自定义正文报告窗口和内容尺寸，按实时偏移投影 |
| 整页吸附 | [PageView](../../widgets/page_view.md) | 每页是一个定长虚拟项 |

## 三个构造，共用一份 State

三个构造的 `viewportBuilder` 均非空。默认构造传入混排构建器，`single` 传入单盒构建器，`viewport` 使用调用方提供的构建器。宿主统一调用 `viewportBuilder(context, state)`；`builder(context, viewport)` 只负责视口外的固定装饰。

滚动区只有一个写入者：[ScrollState](state.dart)。主轴和副轴共用命令与通知逻辑，按物理轴分别保存位置、尺寸和活动代次。停下 X 不会打断 Y；切换主轴时，仍启用双轴的窗口保留原来的 XY。
视口负责测量、布局、投影、命中和语义，不持有第二套位置对象。普通位移在写入后发布；同一轮布局多次修订横向目标时，按最初位置到最终可达位置的净位移发布一次，回到起点或仅修正几何不发位移通知。

- 默认 `Scroll` 必填 `List<Widget> children`。空、单项、多段都使用[混排视口](viewports/virtual/viewport.dart)，不按数量切换类型。只有这里接收 `spacing`、`paintOrder`，缓存由各按需段的 `scrollCacheExtent` 控制。选项的初始位置由 Select 根据面板实际可用高度计算，后续通过本层 `dimensions` 复核。
- [Scroll.single](viewports/single/viewport.dart) 必填 `Widget child`，不创建段目录。single 指一个普通子项，不限制轴数。按需列表、网格和瀑布流仍放到默认构造。
- 单盒少一层段节点，但不自动为正文创建独立绘制层。静态大图或复杂画布滚动时若重绘昂贵，可用 `RepaintBoundary` 包裹正文；不要仅依据节点数量判断帧耗时。
- [Scroll.viewport](viewports/custom.dart) 必填 `viewportBuilder(context, state)`，返回普通 Widget。布局自行处理内部留白、行列、缓存和投影。前两个构造的 `padding` 随内容滚动，三个构造的 `builder(context, viewport)` 都只在窗口外放固定装饰。

三者共享输入、物理、滚动条、刷新、键盘、语义和恢复配置。同 key 切换构造时可以保留 State，旧窗口的尺寸、行命令和运动不能继续作用于新窗口；候选位置按新范围校正。只有默认构造查询本层按需列表，其他两种构造的 `hasList()` 和 `await jumpToIndex(...)` 返回 `false`，增删通知不转发给后代。

### 自定义 RenderBox 的尺寸约定

[完整方格板示例](../../../../../../docs/lib/examples/scroll/viewport.dart) · [布局与换绑说明](../../../../../../docs/docs/scroll/viewport.md)

1. `viewportBuilder` 的 State 与 `Scroll.of(context)` 是同一份。回调只建正文。由正文中**唯一的布局提交者**在 `performLayout` 调用 `state.applyDimensions(viewportSize: size, contentSize: content, correction: delta)`。两个尺寸有限且非负；窗口不含外层固定区，完整内容不重复计算刷新间隙。校正是相对本轮起点的有限 XY 增量，可为负、默认零。
2. 有效布局中返回 `false` 表示最终 XY 与输入不同。直接重读 `state.offset2D`，本帧重新投影或选择行列。若补测需要再次提交，限制循环次数，不重复消费校正。不要用可能到帧尾才更新的 `offset2DListenable.value` 代替当前布局坐标。
3. 未提交时 `hasDimensions` 为 `false`，不会从静态子项猜行程。构建、干布局、固有尺寸、绘制、点击和延迟回调都不是有效提交阶段；调试模式检查实际提交者。不要在这些阶段重试，更不能从旧窗口回写尺寸。
4. 在 `attach` 订阅偏移，`detach` 解绑，`updateRenderObject` 处理 State 和轴向变化。State 身份不变也可能切轴。滚动时复用正文，只在需要换窗时重新布局；绘制、命中、语义和坐标转换共用一次投影，宿主不再平移正文。销毁时只清理自己持有的资源。

## 迁移

- 从 Sliver 迁移时，直接把普通组件和虚拟段放进 `Scroll(children: […])`，不需要适配器。列表、网格、瀑布流分别使用 `VirtualList`、`VirtualGrid`、`VirtualMasonry`。三类段的所有构造都接受 `padding`，默认 `.zero`；原来套在段外的多层留白合并后传给该段即可。
- 默认构造的普通内容主轴长度是各项长度、间距和首尾内边距之和，交叉轴取最大项再加两侧留白，最后按父约束决定视口。松约束下自然收缩；按需段必须有有限窗口。没有单独的收缩开关。
- `scrollAxis` 默认纵向，普通项宽度受限；`overflowX` 显式放开宽度。横排时用 `overflowY` 放开高度。自由平移放开两轴，子项自行提供有限尺寸。网格和瀑布流仍按视口预算排轨道。
- 每个 `Scroll` 的位置、运动和恢复都由本层 `ScrollState` 管理。父级使用稳定的 `GlobalKey<ScrollState>`，后代用 `Scroll.of(context)` 非订阅读取，不需要创建或释放滚动控制器。主轴用 `jumpTo`、`animateTo`；按坐标移动用 `scrollTo`、`scrollBy`。
- 有 `restorationId` 对应的恢复数据时优先使用，否则先读 PageStorage，最后用 `initialPixels` 设置主轴初值。`keepOffset: false` 只关闭 PageStorage。双轴视口停稳后一起保存两个偏移。
- `physics` 接收本库的 [ScrollPhysics](physics/physics.dart)，未指定时调用 `Components.scrollPhysics(platform)`。`ScrollBehavior` 只提供允许拖动的设备、切换轴的按键和目标平台。
- 整组内容使用 `Scroll(padding: const .all(16), children: rows)`。首尾内边距随内容滚动，交叉轴两侧从子项可用尺寸中扣除；视口、裁剪和滚动条不缩小。普通盒单独留白用 `Padding`，虚拟段直接传 `padding: const .all(8)`。仅固定装饰、对齐等布局使用 `builder`。
- `Scroll.maybeOf(context, axis: .vertical)` 返回最近启用纵轴的 `ScrollState`。用 `Scroll.reveal(context)` 从内到外显露目标，或用 `state.ensureVisible(context)` 只移动本层。
- 已知宿主时直接订阅 `offsetListenable`、`offset2DListenable`、`dimensions` 和 `isScrolling`。固定 X 或 Y 用 `dimensionsListenableOf(axis)`；禁用为 null，恢复后继续使用原监听对象。`dimensionsOf(axis)` 返回当前尺寸，主轴 `dimensions` 跟随换轴。
- 祖先用 Flutter 的 `NotificationListener<ScrollNotification>` 接收位移和活动，另用 `NotificationListener<ScrollMetricsNotification>` 观察尺寸。最近一层的 `depth == 0`，双轴仍只算一层；从来源上下文取得本层 State，混用 SDK 列表时还要核对实际来源。布局夹断不伪造位移事件，保持通知冒泡时返回 false。

## 从按下到移动

[ScrollState](state.dart) 持有两条物理轴的偏移、范围和时钟。[输入](internal/input.dart) 在同一个 `Div` 上处理锁轴、换指、取消和键盘。同一轴的定位、拖动、滚轮、惯性与回弹共用[运动逻辑](internal/movement.dart)，新的运动会使旧输入凭证失效。[布局](internal/layout.dart) 和[通知](internal/notifications.dart) 按宿主与物理轴区分绑定，不向视口或选区交出可写位置，也不创建 SDK 的 `Scrollable`、`ScrollPosition` 或手势识别器。

默认构造的所有列表（含空列表）走同一个[段目录](viewports/virtual/internal/segment_index.dart)，按主轴区间查询；单项没有间距。普通项常驻、虚拟项按段开窗。滚动时绘制、命中测试、语义和选区使用同一个坐标变换。双轴共享一棵内容树，两轴独立持有像素、范围和运动。

Windows 的[平滑滚轮](internal/smooth_pointer_scroll.dart)只在帧尾把静止指针的命中截到滚动视口：旧行退出，经过的行不逐个进入。此时[视口](viewport.dart)用 `MouseCursor.uncontrolled` 保留当前系统光标，避免文字光标临时变回箭头；不缓存旧行或旧坐标。续滚期结束或运动被打断后，按最新布局重新命中，不要求用户挪动鼠标。实际移动、按下和滚轮信号仍走完整路径；移鼠后到下一格滚轮前正常跟踪悬停。表格按轴区分移动区域，纵滚不清除固定表头的悬停，横滚不清除固定列的悬停。触控板小步和程序定位不使用这个策略。

## 窗口与条目

预取预算由每个按需段的 `scrollCacheExtent` 决定，默认前后各 `const .pixels(250)`。`.viewport(1)` 按正文实际窗口计算，`.pixels(0)` 关闭该段预取。普通盒、常驻构造和 Scroll 不接收预算。混排目录在等预算时沿用前缀反查；异预算按块记录扩展边界，滚动只检查可能相交的块。预算只改变开窗，不是行高、保活或回收池配置。

1. [行布局](viewports/virtual/internal/rows.dart) 只决定几何。固定行高、固定网格用算术定位；自然行高用[稀疏前缀和](../../foundation/extent_index.dart)，未出现高度差时不分配逐行记录，树状数组只覆盖出现过偏差的前缀，后面的等高部分仍直接换算。表格也用同一份行高索引。
2. [渲染](viewports/virtual/internal/render.dart) 在布局中确定挂载窗口。单段连续列表的缓存仍覆盖可见区时只平移，越过窗口后只处理进出项。尾部新行比估值矮就补到铺满，比估值高则提前停下。前缀变动、重排或远跳时按锚点校准。瀑布流按列选取条目，前滑复用重叠区的测量结果。
3. [常驻](viewports/virtual/internal/eager.dart)、[按需](viewports/virtual/internal/builder.dart)、[复用](viewports/virtual/internal/recycler.dart) 分别管理子树。`builder` 保留主动申请保活的子树，离开窗口后独立布局，平移时不扫描保活区。`recycler` 按 `itemType` 从池中取同类条目，换绑前先解除旧选区。业务状态按数据 ID 保存。
4. `ScrollState.jumpToIndex` 在布局时测量目标并修正偏移；多列表用 `listKey` 指定 VirtualList 自身的 key。数据变化时用 `notifyItemsInserted`、`notifyItemsRemoved` 说明变动区间；排序使用业务 Key 和 `findChildIndexCallback`。

## 拖动接力

鼠标按下滑块或轨道时立即申请[拖动指针锁](../div/event/drag_pointer_lock.dart)。允许鼠标拖动的正文由事件引擎在起拖时自动加锁，滚动活动复用同一把锁。已按下的指针沿原路线继续拖动，途经元素不亮起、不改写光标。松手、取消、设备移除或活动被接管时解锁，按当前位置恢复悬停。普通 `eagerGesture()` 只独占当前指针；触摸和触控板不锁鼠标。

同轴列表只在起手已贴边时把拖动交给仍有行程的外层。一旦某层开始滚动，反向移动和松手惯性仍归它。连续滚轮在同一输入区域保持接收权，移出区域或停顿约 500 毫秒后重新选择。

需要多层分摊同一笔位移时，用 `NestedScroll` 注册 `NestedScrollParent`。正文前从外向内调用 `onNestedPreScroll`，正文走不完的余量从内向外交给 `onNestedPostScroll`，两者都返回**消费量**。松手时 `onNestedPreFling` 返回**剩余速度**。反向列表可在 `onNestedScrollStartFrom` 读取实际方向。

## 平台预设

- [ScrollPhysics](physics/physics.dart) 的 `interactionVelocity` 默认是 240 逻辑像素/秒。低速惯性时按下可直接命中正文，继续拖动则取消点击。回弹和拉伸还需正在归位且剩余位移不超过 2 逻辑像素。设为 0 恢复全程拦截，不改变运动曲线或分页吸附规则。
- 命中后，[滚动输入](internal/input.dart)只在实际接受触摸拖动时通知[事件引擎](../div/event/tap/feedback.dart)推迟子项的按压反馈。静止和低速可点时都适用。内外视口共用本次指针的 100ms 等待时间，轻点不用等满，起滑不闪色。锁定和不接受拖动的短列表不推迟反馈。
- [ClampScrollPhysics](physics/clamp.dart) 在 Android 和 Fuchsia 上生效。位置停在首尾之间，速度降到 60 px/s 后衔接指数尾段，默认以 1 px/s 收尾。
- [硬边界效果](internal/overscroll.dart) 独立于惯性模型。`Components.overscrollBuilder` 默认提供 `StretchEffect.new`，可换成自己的 Widget 构造函数或返回 null。只接收正文、刷新等协作方都没用掉的越界量，不派发系统滚动通知。
- [BounceScrollPhysics](physics/bounce.dart) 在 iOS、Windows、Linux 上使用普通减速率，macOS 使用 `fast: true`。向外拉有阻力，向内甩得足够快时会穿过边界继续滑行。短内容需要回弹时使用 `alwaysScrollable: true`。
- [运动调度](physics/motion.dart) 只维护当前轴的时钟与实际位移。双轴可共用同一个不可变物理对象，但不能共用一条正在运行的惯性曲线。

`ComponentProvider` 的 `scrollbarBuilder` 与 `refresherBuilder` 提供默认实现，每个视口可以单独覆盖。滚动条构建器可返回 `const NoScrollbar()` 关闭滚动条。直接传入 `onRefresh` 即可启用平台刷新器。

设置 `onRefresh` 后，`state.showRefresh()` 主动刷新，同一次请求共享一个 Future。`state.closeRefresh()` 只提前收起指示器，不取消请求。不同滚动区可以同时共用一个 `Refresher` 外观配置；手势、请求、动画和关闭均由各自的 State 管理。见[按钮与下拉刷新示例](../../../../../../docs/lib/examples/scroll/refresh.dart)。

## 滚动条

```dart
Scroll(
  scrollbar: const .new(
    alwaysVisible: true,
    thickness: 6,
    activeThickness: 9,
  ),
  onRefresh: reload,
  children: rows,
)
```

默认滚动或悬停时出现，离开后延迟淡出。`alwaysVisible` 只在有可滚动范围时常驻；`interactive: false` 只显示进度。传入 `scrollbar: const NoScrollbar()` 可关闭所有方向的滚动条。

自行放置滚动条时，调用 `bar.build(context, child, state, axis)`。两个方向传入同一个 `ScrollState`，用 `state.axisDirectionOf(axis)` 读取实际方向。外置轨道可把滚轮信号交给 `state.handlePointerSignal(axis, event, details)`，让未消费的位移继续传给外层。

平台决定外观，交互看本次按下的指针类型：

- 鼠标主键按下空白轨道，滑块中心立即对齐指针，按住可继续拖动。直接按下滑块则保留原抓点。
- 手指或触控笔长按可见滑块，收到一次系统默认长按反馈后即可拖动。短按、提前滑动或长按空白轨道都不定位。

## 刷新距离

`triggerExtent` 是松手触发距离，不从指示器的实际尺寸推断。选择 `movesContent: true` 后指示器占用顶部间隙，否则悬浮在正文上。`refreshingExtent` 控制任务进行中的停靠距离，`finishDelay` 控制完成提示。iOS 默认触发和停靠距离均为 60 逻辑像素，最大拉距为 250。自定义刷新器继承抽象类 `Refresher`，实现 `triggerExtent` 和 `buildIndicator`。监听传入的 `ValueListenable<RefreshSnapshot>`，从每次更新的快照读取 `progress` 和 `status`。

[滚动回归](../../../../test/src/cores/scroll/) · [仅测滑动的 Windows Profile 基线](../../../../../benchmarks/test/src/cores/scroll/virtual/README.md)
