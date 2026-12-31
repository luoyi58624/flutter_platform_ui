# Scroll

从 `package:core_widgets/cores.dart` 导入。可运行的 [普通滚动](../../../../../../docs/docs/scroll/index.md)、[虚拟列表与网格](../../../../../../docs/docs/scroll/virtual.md)、[溢出与二维拖动](../../../../../../docs/docs/scroll/two-axis.md)、[编辑器](../../../../../../docs/docs/scroll/editor.md) 和 [表格](../../../../../../docs/docs/scroll/table.md) 在 docs；这里说明实现和迁移。

| 需要 | 入口 | 何时布局 |
| --- | --- | --- |
| 表单、弹窗正文 | `Scroll(children: [widget])` | 一次布局整块内容，视口在约束内收缩 |
| 常驻的行或列 | `Scroll(children: rows)` | 布局全部，按偏移查找可见区，只画相交项 |
| 长列表、网格或瀑布流 | `Scroll(children: […])` | `builder` 按需创建，`recycler` 复用同类子树，`children` 全部常驻 |
| 宽表格、不换行编辑器 | `Scroll(overflowX: true, children: rows)` | 纵向正文，横向行程按内容宽度计算 |
| 可斜拖的面板 | `Scroll(scrollAxis: null, children: [panel])` | 纵排，正文同时消费 x、y |
| 整页吸附 | [PageView](../../widgets/page_view.md) | 每页是一个定长虚拟项 |

## 迁移

- 从 Sliver 迁移时，直接把普通组件和虚拟段放进 `Scroll(children: […])`，不需要适配器。列表、网格、瀑布流分别使用 `VirtualList`、`VirtualGrid`、`VirtualMasonry`。在虚拟段外加留白用 `VirtualPadding(padding: const .all(8), child: segment)`。
- `children` 统一接收列表。普通内容的主轴长度是各项长度与间距之和，交叉轴取最大值，再按父约束决定视口。松约束下自然收缩；虚拟段必须有有限窗口。没有单独的收缩开关。
- `scrollAxis` 默认纵向，普通项宽度受限；`overflowX` 显式放开宽度。横排时用 `overflowY` 放开高度。自由平移放开两轴，子项自行提供有限尺寸。网格和瀑布流仍按视口预算排轨道。
- 每个 `Scroll` 的位置、运动和恢复都由本层 `ScrollState` 管理。父级使用稳定的 `GlobalKey<ScrollState>`，后代用 `Scroll.of(context)` 非订阅读取，不需要创建或释放滚动控制器。主轴用 `jumpTo`、`animateTo`；按坐标移动用 `scrollTo`、`scrollBy`。
- 有 `restorationId` 对应的恢复数据时优先使用，否则先读 PageStorage，最后用 `initialPixels` 设置主轴初值。`keepOffset: false` 只关闭 PageStorage。双轴视口停稳后一起保存两个偏移。
- `physics` 接收本库的 [ScrollPhysics](physics/physics.dart)，未指定时调用 `Components.scrollPhysics(platform)`。`ScrollBehavior` 只提供允许拖动的设备、切换轴的按键和目标平台。
- 整组内容使用 `Scroll(padding: const .all(16), children: rows)`。首尾内边距随内容滚动，交叉轴两侧从子项可用尺寸中扣除；视口、裁剪和滚动条不缩小。单项留白用 `Padding` 或 `VirtualPadding`。仅固定装饰、对齐等布局使用 `builder`。
- `Scroll.maybeOf(context, axis: .vertical)` 返回最近启用纵轴的 `ScrollState`。用 `Scroll.reveal(context)` 从内到外显露目标，或用 `state.ensureVisible(context)` 只移动本层。
- `ScrollObserver` 只观察下一层滚动区。`onScroll(state, axis)` 和 `onDimensions(state, axis)` 分别报告偏移与尺寸变化，不派发 SDK 滚动通知。主轴监听 `offsetListenable`、`dimensions`，双轴监听 `offset2DListenable` 并按需查询 `dimensionsOf(axis)`；`isScrolling` 表示任一轴是否正在滚动。

## 从按下到移动

[ScrollState](state.dart) 随组件创建、更新和释放各轴的状态与时钟。[输入](internal/input.dart) 在一个 `Div` 上注册 `EventEngin` 回调，处理锁轴、换指、取消和键盘。同一轴的程序定位、拖动、滚轮、惯性与回弹共用一份[内部状态](position.dart)。新的运动会使旧的输入凭证失效。视口监听位置，尺寸和范围通过一次 `applyDimensions` 提交，不创建 SDK 的 `Scrollable`、`ScrollPosition` 或手势识别器。

单项没有间距。所有列表（含空列表）走同一个[段目录](virtual/internal/segment_index.dart)，按主轴区间查询；普通项常驻、虚拟项按段开窗。列表视口见 [virtual/viewport.dart](virtual/viewport.dart)。滚动时绘制、命中测试、语义和选区使用同一个坐标变换。双轴共享一个内容树，两轴独立持有像素、范围和运动。

Windows 的[平滑滚轮](internal/smooth_pointer_scroll.dart)只在帧尾把静止指针的命中截到滚动视口：旧行退出，经过的行不逐个进入。此时[视口](viewport.dart)用 `MouseCursor.uncontrolled` 保留当前系统光标，避免文字光标临时变回箭头；不缓存旧行或旧坐标。续滚期结束或运动被打断后，按最新布局重新命中，不要求用户挪动鼠标。实际移动、按下和滚轮信号仍走完整路径；移鼠后到下一格滚轮前正常跟踪悬停。表格按轴区分移动区域，纵滚不清除固定表头的悬停，横滚不清除固定列的悬停。触控板小步和程序定位不使用这个策略。

## 窗口与条目

1. [行布局](virtual/internal/rows.dart) 只决定几何。固定行高、固定网格用算术定位；自然行高用[稀疏前缀和](../../foundation/extent_index.dart)，未出现高度差时不分配逐行记录，树状数组只覆盖出现过偏差的前缀，后面的等高部分仍直接换算。表格也用同一份行高索引。
2. [渲染](virtual/internal/render.dart) 在布局中确定挂载窗口。单段连续列表的缓存仍覆盖可见区时只平移，越过窗口后只处理进出项。尾部新行比估值矮就补到铺满，比估值高则提前停下。前缀变动、重排或远跳时按锚点校准。瀑布流按列选取条目，前滑复用重叠区的测量结果。
3. [常驻](virtual/internal/eager.dart)、[按需](virtual/internal/builder.dart)、[复用](virtual/internal/recycler.dart) 分别管理子树。`builder` 保留主动申请保活的子树，离开窗口后独立布局，平移时不扫描保活区。`recycler` 按 `itemType` 从池中取同类条目，换绑前先解除旧选区。业务状态按数据 ID 保存。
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

设置 `onRefresh` 后，可用 `state.refresh()` 主动刷新，`state.closeRefresh()` 只收起指示器，不取消请求。也可以从 `ComponentProvider.of(context).refresherBuilder(context)` 获取预设或自行创建刷新器，传给 `Scroll.refresher`，在同一个实例上调用 `show()`、`close()`。一个刷新器同时只能绑定一个列表。见[按钮与下拉刷新示例](../../../../../../docs/lib/examples/scroll/refresh.dart)。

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
