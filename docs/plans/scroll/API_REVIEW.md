# Scroll 第二轮独立审核与执行计划：收回控制权，分清布局、状态与通知

> **交付对象：负责重构的会话。本文是执行清单，不是验收报告。** 2026-12-29，交接源码基线为 dev 上的 `2755a041`（统一双轴滚动，移除外部驱动和表格专用视口）。R1–R8 来自该提交之前的独立工作树，须在交接版本复测。开始前重新核对当前工作树、公开导出、调用方和已有测试；已由其他会话完成的项只补证据，不重复改写。

**建议顺序：** P0 基线 → P1 Select → P2 状态与校正 → P3 官方通知 → P4 刷新 → P5 缓存 → P6 交叉回归 → P7 全面验证。每个阶段先补相应测试，再改实现。若调整顺序，说明依赖并保持各批可编译。

目标：业务只操作 `ScrollState`，布局可以在同一帧内稳定内容位置；子树按需订阅状态，祖先通过 Flutter 通知观察。普通滚动不承担具体列表的预取策略，Select、表格、树和分页不向内核注入业务逻辑。

## 0. 先确认范围与接口

以下路径简写：`C = packages/core_widgets/lib/src`，`S = C/cores/scroll`，`T = packages/core_widgets/test/src/cores/scroll`。涉及的源码以符号名为准，行号可能随并行工作移动。

| 项目 | 执行目标 | 不能用来替代的做法 |
| --- | --- | --- |
| Select 定位 | 删除 `Scroll.adjust` 及下游回调；Select 管首帧初值、后续高亮和尺寸变化 | 改名为另一个布局回调、打开后先显示第 0 行再跳 |
| 统一状态 | 保留主轴和 XY 读数，补齐按轴尺寸订阅；一个最终状态派生监听、通知、持久化 | 让业务拿可写位置、每帧重建整个 Scroll 子树 |
| 布局校正 | 移除 `ScrollState` 类上的 `correctBy` 实例成员；保留内部静默校正能力 | 全部改成 `jumpTo`、换个公开名字、把表格/树塞回 Scroll |
| 祖先观察 | **彻底删除 `ScrollObserver`**，使用 Flutter 原生通知类型与冒泡链 | 保留兼容壳、同名别名、自定义 Observer/通知总线、恢复 SDK Scrollable |
| 刷新 | `ScrollState.showRefresh()` / `closeRefresh()` 是唯一主动操作；`Refresher` 只提供配置与指示器 | 保留 `refresh()` 别名或让 Refresher 继续持有实例绑定 |
| 虚拟缓存 | 删除 `Scroll.scrollCacheExtent`，按需虚拟段各自持有预算 | 给 Scroll 换个 cache 参数、按全页最大值给每段开窗 |
| 已发现的回归 | 先复现下方 R1–R8，按归属修复；分页在 PageView 修 | 把旧会话的通过数当成这批交叉场景的结果 |

用户明确的删除、迁移边界优先。下文的 **按轴监听命名、通知时序细则和缓存索引策略是审核建议**，不是用户已逐字指定的 API；实现前先汇报目标签名、代价和影响范围。遇到必须新增公开类型、改变既定交互、无法兼顾首帧或性能的冲突，先讲清楚再继续，不能自行引入兼容层。

**本轮不顺手做：** 不调整 `jumpTo/animateTo/scrollTo` 命名体系，不删 `pinToEnd`、`paintOrder`、`spacing`、`builder`；不新增 `ScrollMode`、`ScrollDriver`、`ScrollBindings`、`VirtualListController`、表格参数或第二个滚动宿主。`handlePointerSignal` 有 WinUI 外轨调用，本轮只回归，不借此扩大公开输入协议。不把 `jumpToIndex` 擅自扩展到 Grid/Masonry。

### 期望的业务用法（目标代码，当前未全部实现）

```dart
// 保存在页面 State 中；没有外部控制需要时不传 key。
final scrollKey = GlobalKey<ScrollState>();

// 在 build 中使用。每段独立配置，外层不关心预取。
Scroll(
  key: scrollKey,
  overflowX: true,
  spacing: 12,
  onRefresh: reload,
  children: [
    const SizedBox(height: 48),
    VirtualList.builder(
      key: const ValueKey('orders'),
      itemCount: orders.length,
      itemExtent: 48,
      scrollCacheExtent: const .pixels(0),
      itemBuilder: buildOrder,
    ),
    VirtualGrid.builder(
      itemCount: photos.length,
      crossAxisCount: 3,
      scrollCacheExtent: const .viewport(1),
      itemBuilder: buildPhoto,
    ),
  ],
)
```

```dart
// 从正文或 builder 内非订阅读取；页面外部按钮改用 scrollKey.currentState。
final state = Scroll.of(context);
final horizontal = state.dimensionsListenableOf(.horizontal);
await state.showRefresh();
// 另一个关闭按钮可以在请求进行中调用 state.closeRefresh()。
```

公开入口核对 [cores.dart](../../../packages/core_widgets/lib/cores.dart) → [scroll/index.dart](../../../packages/core_widgets/lib/src/cores/scroll/index.dart)。对照 [Scroll 构造](../../../packages/core_widgets/lib/src/cores/scroll/scroll.dart) 逐项列最终签名：按审核基线仅移除 `adjust`、`scrollCacheExtent`，27 个具名参数变为 25 个（含 key）。勿通过其他包、barrel、扩展或回调重新导出内部位置对象。

## 1. P0：锁定回归基线，先加测试

下面是**上一轮独立隔离探针**的结果，非仓库已提交的用例，亦非当前工作树的通过/失败总数。临时探针已清理。实现者应把最小场景落进现有测试目录，记录基线、错误值、修复后的值。若最新版本已修复，保留回归测试并标明首次复测结果。

共同环境：除特别说明外用 `EventEngin.root`、LTR、居中紧约束 300×500、`physics: .clamp`、关闭滚动条，定高列表 100 行、行高 40。先拿行命令 Future 再 pump，最后 await；不要在尚未布局时直接等行命令。使用最终像素、实际屏幕坐标、通知次数与返回值断言，不只测“没有异常”。

| ID / 归属 | 复现步骤 | 旧探针实测 → 验收 |
| --- | --- | --- |
| 对照 / axes | `overflowX: true`，两块 500×500，间距 12。拖 (-40,-80)，归零后改 `scrollAxis: null` 重测 | 明确纵轴 (0,80)，自由 (40,80)，主轴 max=512、副轴 max=200，builder 能读到同一 State |
| R1 / 混排定位 | `[VirtualList.builder(10 行 × 40), SizedBox(height: 1000)]`；`jumpToIndex(9)`，alignment=0 | max=900，返回 true 却停在 0 → offset=360，目标顶边与视口顶边重合 |
| R2 / 锁轴接力 | 纵向父允许 X 溢出，第一项内嵌 300×150 横向 Scroll（内容宽 900）先到尾 600，第二项宽 800 高 1000。再向左拖内层 90 | 父 X=70 → 0；另测自由父可以接力、同向父照常接力、滚轮/轨道仍可横移 |
| R3 / 宽度 | 纵向懒列表允许 X，首行宽 800，其余 300；滚至 (250,1800)，首行离窗，等价重建同一 State | X 与 maxX 从 (250,500) 变 (0,0) → 保持 (250,500)。再真删最宽行，不得永远残留空白 |
| R4 / 恢复 | 同一 PageStorageBucket + PageStorageKey，先 jumpTo(80)，再 jumpToIndex(30)，停稳、卸载、重挂 | 1200 恢复成 80 → 1200。补 keepOffset=false、restoration、双轴及取消场景 |
| R5 / 状态与通知 | 清空初次布局记录，`jumpToIndex(30)`，同时监听 offset 和祖先事件 | offset=1200，Listenable 1 次、旧 Observer 0 次 → 最终值一致，1 次有效 Update，尺寸不变时 0 次 Metrics |
| R6 / 显露 | builder 左右各 10，正文宽 500，目标在正文 x=400..450，`ensureVisible` 默认最短距离 | x=160，目标右边到外框 300 → x=170，右边到 290。补 RTL、横排副轴、嵌套和固定装饰 |
| R7 / 命令互斥 | 初始 0，同帧 `pending = jumpToIndex(30)` 后 `scrollToStart()` | (true,1200) → (false,0)。再测 `scrollTo(y: 0)`、stop、另一轴命令与移除目标 |
| R8 / 分页 | 5 页，宽 300，从 0 以 500ms 线性动画到页码 2，200ms 时宽改 600 | 终点 600px / 页码 1 → 1200px / 页码 2。另测共享 PageDriver、打断、零尺寸和比例变化 |

建议落点：`T/axes_test.dart`、`state_test.dart`、`two_axis_binding_test.dart`、`virtual/segments_test.dart`、`virtual/geometry_test.dart`、新增 `notification_test.dart`，以及 `test/src/widgets/page_view_pointer_test.dart`。不要把九项堆在一个依赖内部类的黑盒脚本里。

## 2. P1：把选项定位交还 Select，删除 Scroll.adjust

### 现状与结论

- 仓库中 `Scroll(adjust: …)` 唯一业务调用是 [Select 面板](../../../packages/core_widgets/lib/src/base_widgets/forms/select/panel.dart)。`S/state.dart` 把它传给主轴 `bind`，`S/position.dart` 在 `applyDimensions` 首次测量或范围变化时调用，并且有回调时关闭 `preserveAnchor` 的普通锚点策略。它不是每一笔滚动的回调。
- [SelectState](../../../packages/core_widgets/lib/src/base_widgets/forms/select/state.dart) 已有 `_scroll`、`_reveal`、`_revealActive`、`_offsetFor` 和 `jumpTo`。原位打开按**业务选中值**对齐，包括禁用项；键盘导航后按**当前高亮**做最短显露。二者不能合并成“始终滚到选中项居中”。
- **可以用现有 ScrollState 完成后续定位。首帧必须给对初值**：`jumpTo` 在没有尺寸时会忽略，全部改为 post-frame 会先画错一帧。首帧不依赖离窗行的 BuildContext，亦不调用 `ensureVisible` 去找尚未构建的条目。

### 执行步骤

1. [Popup 布局](../../../packages/core_widgets/lib/src/cores/popup/popup.dart) 的 `_layoutPanel → heightLimitBuilder → _SelectAnchor.measure` 已由目标中心、行高、上下 insets、可视区和限高算出 `scrollOffset = 面板顶 - 整列原点`。在该次测量之后、真正创建列表的布局回调中把它给 `Scroll.initialPixels`；不要在测量前读取 late 字段，不再重复扣品牌内边距。Select 自己决定每次打开的位置，使用 `keepOffset: false` 避免旧 PageStorage 覆盖。
2. 无原位锚点（搜索、多选、自定义 placement 等）时，在品牌外壳扣完 padding 后读取**列表实际可用高度** h。对定高 e、高亮 i、当前像素 p，令 `top=i*e`、`room=h-e`；`room<0` 时目标为 `top-room/2`，否则为 `p.clamp(top-room,top)`，最终夹到合法范围。初次 p=0，初始最大值按实际内容求，后续用 State 的 min/max。空列表、无活动项、零尺寸不要算非法目标。抽成 Select 私有计算，首帧和后续共用。
3. 上下键、Home/End、查询变化、等长重排、活动值变化沿用 `_revealActive` 和 `jumpTo`。键盘/字体/窗口导致的可用高度变化，只从本层 `dimensions` 或 `ScrollMetricsNotification` **选一种**触发复核；只有目标不同才改位置。不要从 offset 监听内反复追高亮；滚轮、拖动、惯性、悬停和普通 rebuild 不能吸回。
4. 重开时 Popup 可能复用仍在退场的 State，修改 `initialPixels` 不会重置它。按打开代次失效旧回调，复用时在新几何已知后重新定位；确需同帧重置时优先让 Select 在一次新打开时新建列表身份，或用已有包内校正路径，不得逐 build 换 key、丢焦点、给 Scroll 新加特殊 API。通过首帧和焦点测试选定做法。
5. 删除 `S/scroll.dart` 构造、字段、注释，`state.dart` 传参，`position.dart` 的 bind 参数、`_adjust`、applyDimensions 分支及锚点特判。不要全局替换同名的 Slider.adjust 或 `virtual/viewport.dart` 的局部差值。验证恢复通用锚点后与 Select 自己的显露不会打架。

**验收**：`test/src/base_widgets/forms/select/select_test.dart` 中 1 万项第 7315 项禁用、上下留白 3/7，打开后**第一次 pump** 就对准触发器，不挂载第 0 行；不足一行时稳定居中，恢复高度后完整显露。补快速关开且值已变、异步换序、键盘挤压、手动滚动后 rebuild、搜索/多选、空列表。回归 `packages/win_ui/test/controls/combo_box_test.dart` 的 RTL、贴边和大字号；不能以多 pump 掩盖闪跳。

## 3. P2：保留布局校正，撤掉业务层的 correctBy；统一状态发布

### 3.1 它解决的问题

屏幕上的位置 = 内容坐标 − 滚动偏移（以正向主轴举例）。用户正在看内容坐标 420 的行，偏移 400，屏幕上是 20。上方若干行实测共增高 32，该行坐标变为 452。要让屏幕位置仍为 20，布局内必须把偏移同时变为 432。**数值变了，用户并没有滚动 32。** 如果旧 max 只有 400，普通 jump 会被截回 400；如果等到下一帧才跳，当前帧已错位。

[Flutter ViewportOffset.correctBy](https://api.flutter.dev/flutter/rendering/ViewportOffset/correctBy.html) 同样把布局校正和用户定位分开。这里只借鉴时序，不引入 SDK 的控制器或滚动视口。

| 路径 | 正确语义 | 不应做什么 |
| --- | --- | --- |
| `jumpTo/scrollTo`、拖动、滚轮、动画 | 命令或输入接管指定轴，按当前有效范围移动，更新公开值与事件 | 用静默校正逃避取消、通知或保存 |
| `correctBy(delta)` | 在实测时修正本轮临时坐标；不接管动作，不依据上一帧边界截断 | 布局中 notify、setState、启动动画、对外派发多次滚动 |
| `applyDimensions` | 当前几何提交后按新 min/max 收敛，必要时同帧补一次窗口；保留合法回弹和贴底策略 | 产生重复修正循环，或将临时值保存为最终位置 |
| `jumpToIndex` | **命令**，只是目标需要等布局实测。必须追踪发起、取消和最终位移 | 因底层用 correction 就把它当成被动校正 |

### 3.2 每个写入者的迁移

- [ScrollState](../../../packages/core_widgets/lib/src/cores/scroll/state.dart) 删除类上的 `@internal void correctBy(...)`。注解并非语言级私有。利用已有且未导出的 [ScrollInternals](../../../packages/core_widgets/lib/src/cores/scroll/internal/host.dart) 扩展承接包内窄方法，例如 `correctLayoutBy(double delta, {Axis? axis})`。若删 host 文件可把扩展并入 state.dart；只在需要的包内 library 显式 `show ScrollInternals`。不经 `cores.dart` 或品牌入口导出，不新建公开位置、控制器或 callback。校验 mounted、位置存活、轴已启用、有限且非零差值；校正后目标也须有限。外部只导入公开包的探针应无法解析此方法。
- [Table 正文](../../../packages/core_widgets/lib/src/base_widgets/data/table/viewport.dart)：`table.dart` 是 library，修改它的内部 import。`performLayout` 内只累计锚点之前**本轮新测**行高差，再按焦点行做最小修正，用新的实测总长补窗。滚动范围仍归父视口。表格主动 reveal 已有合法尺寸时保留普通跳转；固定行与焦点身份不可丢。
- [TreeWidths](../../../packages/core_widgets/lib/src/base_widgets/data/tree/width.dart)：已测节点继续 `scrollTo(x: …)`。未测深层节点在 `report` 时首次得到实际前缀和宽度，旧 maxX 可能为 0；只在目标、代次、State 仍匹配时使用内部路径，同帧用新宽度约束。折叠、删除和请求被替代时清 pending。用户显式键盘定位造成的有效位移应按命令提交，不能因为晚测量而永久静默。
- [混排视口](../../../packages/core_widgets/lib/src/cores/scroll/virtual/viewport.dart)：刷新让位间隙变化、前置段长度变化、段内锚点变化走内部校正。分别确认使用的坐标系和已消费差值；同帧多段变化只跟随当前阅读锚。显式行目标优先于普通阅读锚；不要靠 Set 遍历中最后一笔非零值覆盖前一笔，也不要把多个无关锚点直接相加。
- [位置实现](../../../packages/core_widgets/lib/src/cores/scroll/position.dart)：保留底层 `correctBy` 的静默语义。恢复初始位置、[PageView](../../../packages/core_widgets/lib/src/widgets/page_view.dart) 换宽按页内比例重算也会先于尺寸提交发生，不能粗暴断言只允许在某个 RenderObject.performLayout 栈内调用。分页目标仍由 PageView 掌管。
- **边界测试**：上方行增高、缩小、插删且锚本身消失，滚动中纠偏不打断惯性，贴尾追加跟随且离尾不跟随；树深层 End/Home、RTL、删除峰值、表格编辑中固定/解除固定、刷新间隙收起。布局多轮校正后只出现一次最终值，无构建期异常、空白帧、额外滚动动作或死循环。

### 3.3 监听接口：状态是现在的值，通知是发生的事件

建议保留现有四个只读通道，只补一个按**物理轴**取尺寸的稳定入口。不要把所有像素、速度、范围放进一个每帧重建的全量对象。

```dart
ValueListenable<double> get offsetListenable;           // 跟主轴
ValueListenable<Offset> get offset2DListenable;         // dx 固定为 X，dy 固定为 Y
ValueListenable<bool> get isScrolling;                 // 两轴活动取或
ValueListenable<ScrollDimensions?> get dimensions;      // 跟主轴
ValueListenable<ScrollDimensions?> dimensionsListenableOf(Axis axis);
```

- 同步读数 `offset / offset2D / dimensionsOf(axis) / axisDirectionOf(axis)` 保持不变。`ScrollDimensions` 仍是 `({double viewport, double min, double max})`。`Scroll.of/maybeOf` 非订阅。禁止恢复 `motion` 公开枚举。按轴值首次测量前及轴禁用时为 null；已启用、测得零行程是非 null 的 min=max，二者不同。
- 同一 State、同一物理轴重复取得相同监听对象，按需分配，不因订阅凭空创建副轴。切换主轴时 `dimensions` 继续跟主轴；原 X 订阅仍是 X。撤掉 X 只发一次 null，恢复后原监听能收到新值。已有主轴通道监听身份也不能变。卸载解除全部内部订阅，失效回调不再读祖先。
- 统一 `_changed / _pan / _range / _width / _schedule / _publish / _save` 的提交顺序。普通有效位移在非布局阶段同步可读；layout、恢复、换轴产生的变更只登记脏轴，在安全帧尾一起读取**最终**位置、尺寸和活动。不在每个 setter 里另起一条 timer / microtask 通道。无变化不发、不分配未订阅的二维监听。
- 推荐把同一次立即 `scrollTo(x:…, y:…)` 看成一次 XY 写入：两个轴都已落定，XY 通知一次；两个轴各自有位移事件。独立输入/独立动画不为凑原子性延迟一帧。测试监听回调内同步读 State、二维值与事件快照一致；若依次写多个 ValueNotifier 导致观察到半份旧值，先提交统一内部快照，再通知变化通道。无需把所有通道合并成一个公共 notifier。
- 拖动→惯性→回弹期间 `isScrolling` 不闪 false。停止某轴不误停另一轴；瞬时命令不要引入一帧虚假忙碌。按轴解绑旧 ticker 和监听；校验 listener 内重入、布局中切轴、GlobalKey 移接和 dispose 后的延迟回调。
- 位置记忆不只依赖 `isScrollingNotifier` 的停止边沿。显式延迟命令完成、静止时布局纠偏并稳定后也要核对已保存值；全轴停稳时比较去重后写一次。`keepOffset` 只控制 PageStorage；系统 restoration 沿用自身启用条件。首次恢复优先于 initialPixels，不在恢复/尺寸未就绪时把 0 写回。双轴按物理 X/Y 对应，横纵换主轴不能互换旧坐标；单轴旧值仍按主轴解释。校正过程中间值不落盘。

### 3.4 R1、R4、R5、R7：行号定位必须完整提交

1. [RenderVirtualItems.revealIndex](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/render.dart) 沿用现有请求与取消机制。发起时记住实际所属轴、目标列表身份、原始像素和命令代次；新同轴有效命令在“目标像素等于当前值”的早退**之前**取消旧行请求，另一轴的命令不取消它。stop、新行命令、列表移除/替换、State 卸载都只完成一次 false。
2. 行布局只提供目标的段内坐标与条目尺寸。按统一主轴正向逻辑坐标换算：`目标 = 段起点 + 行起点 − alignment × (实际窗口长度 − 行长)`。段起点包括已生效的前置段、间隔、刷新间隙与 VirtualPadding 起边，不能扣两遍。由真实视口按整页最终范围裁剪，不能拿 `layout.total - viewportExtent` 当全局上限。后续兄弟和末尾 padding 都贡献合法行程。反向投影只做一次。
3. 实测、修正、补窗在同一布局内完成，不遍历中间所有业务行。最终请求仍有效时，按最终值更新监听、处理持久化、按下节派发事件，再完成 Future；若两轴还在运动则登记待存，最迟最后一轴停稳时落盘。不能用“仍 attached”代替目标是否有效 / 命令是否已被替代。已对齐可返回 true，但不造位移。
4. 增测 `VirtualList.separated` 的业务序号、多个列表按 listKey 消歧、首尾 padding、reverse、空列表、目标被移除、同帧两条命令和监听回调重入。保留 `T/virtual/segments_test.dart` 对远跳工作量的限定。

## 4. P3：彻底移除 ScrollObserver，改走 Flutter 官方通道

### 4.1 哪条通道负责什么

- 已知某个 State，想读取现在的状态、控制滚动、驱动局部布局：直接用 State 及其 ValueListenable。**不要**先接收自己发出的冒泡通知再驱动同层视口。
- 祖先不知道后代具体哪个 Scroll 会移动：用 [NotificationListener](https://api.flutter.dev/flutter/widgets/NotificationListener-class.html) 接收 [ScrollNotification](https://api.flutter.dev/flutter/widgets/ScrollNotification-class.html)。只关心位移时判断 `ScrollUpdateNotification`。
- 视口大小或内容范围变化、初次测量：独立监听 [ScrollMetricsNotification](https://api.flutter.dev/flutter/widgets/ScrollMetricsNotification-class.html)。它不是 `ScrollNotification` 的子类；不能只包一层后在同一泛型回调里判断两者。不要把尺寸转成假 Update。
- 现有内核没有 SDK Scrollable 自动代发通知，必须主动派发。沿用现有输入、物理与嵌套协商，不为发通知套第二个 ScrollView。规范以工程实际 Flutter SDK 为准，重点核对 `widgets/scroll_notification.dart`、`scroll_position.dart`、`viewport.dart` 与 `notification_listener.dart`。

消费示意（仅记录状态，实际 UI 按需要更新；两个回调各自过滤 depth 和轴）：

```dart
NotificationListener<ScrollMetricsNotification>(
  onNotification: (n) {
    if (n.depth == 0 && n.metrics.axis == .vertical) {
      readRange(n.metrics);
    }
    return false;
  },
  child: NotificationListener<ScrollNotification>(
    onNotification: (n) {
      if (n.depth == 0 && n is ScrollUpdateNotification) {
        readPosition(n.metrics);
      }
      return false;
    },
    child: content,
  ),
)
```

### 4.2 发送端与事件次序

1. 移除 `S/index.dart` 导出、`internal/host.dart` 中的类、`state.dart` 的 `_observer`、依赖注册、回调及用于隔离嵌套的空 Observer。发布点接入 P2 的有效状态变更。每次使用新通知和该轴的不可变 `FixedScrollMetrics` 快照（可复用 position.metrics 的构造逻辑），含正确的 pixels、min/max、viewport、axisDirection、devicePixelRatio。不能在传播后复用已经修改 depth 的通知对象。
2. 从本层 State **之下、真实视口 Element 之上**的稳定 context 发送，例如 `_viewKey.currentContext`；事件的 context 与 dispatch 起点一致。不要从 `ScrollState.context` 派发后让 `Scroll.maybeOf(n.context)` 错拿外层。`_viewKey` 必须仍能直达真实 VirtualViewport，不能指到 ScrollAxisPort、外部 Padding 或其他嵌套列表，否则 `findList` 会失效。检查挂载、激活状态、轴/视口身份和代次；停用及销毁阶段不能再查祖先。
3. 给 `VirtualViewport` 的 MultiChildRenderObjectElement 采用 SDK 的 `NotifiableElementMixin` + [ViewportElementMixin](https://api.flutter.dev/flutter/widgets/ViewportElementMixin-mixin.html)。一层真正的滚动视口只计算一次深度，副轴端口、留白、刷新装饰不能重复计数。本层事件在最近的外部监听器处 depth=0，内层穿过一个外层 viewport 后为 1。不要靠吞掉全部内层通知实现过滤。builder 固定区的独立 Scroll 不一定穿过正文 viewport；需要唯一目标时校验来源，不只看 depth。
4. **每轴独立**判断 Start / Update / End，不能从两轴 OR 后的 `isScrolling` 反推。连续拖动接惯性/回弹只开启、结束一次；运动中多次 Update。普通有效跳转与已落定的显式行跳转发 Start → Update → End，delta 为实际新旧逻辑像素之差；事件快照与该阶段对应。无位移、已取消的待执行命令不伪造 Update。一次手势同时移动 XY 时按轴各报，不把另一轴读数装入主轴事件。
5. 用户方向变化按真实输入发 `UserScrollNotification`，结束回到 idle；程序定位不冒充用户拖动，不构造虚假 dragDetails。`OverscrollNotification` 只报告真实未被正文、刷新、嵌套协作或现有边缘效果消费的越界，不把正常回弹位置变化重复计算成越界，不激活第二套发光/拉伸。保留 `T/refresh/android_test.dart` 的“拉出期和现有惯性触顶不重复派发越界”断言。事件只观察，不参与位移分配。
6. 尺寸在初次可用、范围/视口/有效方向改变时按轴派发，布局结束后同帧去重；两轴初次各一次。等价重建不重复；纯宽度缩小导致像素被夹断，只更新状态和尺寸，不当作用户命令。纯锚点校正只更新最终状态，尺寸未变也不发 Metrics。关闭副轴时没有合法 metrics 可伪造，按轴监听变 null，轨道侧主动清旧绑定。
7. 非布局普通位移先更新 State 再同步 dispatch；构建/布局中的结果等稳定后发布。异步处理前在回调里**同步**提取 depth、轴、快照和来源 State，之后复核是否仍有效；不要延迟读取已继续冒泡的 depth。监听器默认返回 false，确需截断才返回 true。同步监听内如果启动新命令，旧命令不可继续回写。不可用通知做必须首帧完成的定位。

### 4.3 消费端逐个迁移，不允许只删导出

| 文件 / 模块 | 要保留的行为 |
| --- | --- |
| `C/base_widgets/navigation/scaffold.dart` | 正文的首层垂直 Update + Metrics，用 metrics 算顶部阴影（反向看 max）；排除顶栏、底栏及内嵌列表。初始非零、恢复、滚回顶部、正文换空态要正确。若被动校正能跨顶部且不改尺寸，绑定已发现的正确 State 的最终值，不伪造 Update |
| `packages/material2_ui/lib/src/components/feedback/dialog.dart` 两处 | 只听首层垂直 Metrics，验证焦点仍挂载、属于同一 State，再显露；旋转、软键盘、长标题/按钮区与内层输入框不抢定位 |
| `packages/win_ui/lib/src/controls/scroll_frame.dart`、`scroll_strip.dart` | 尺寸通知识别宿主，复用其 State；两条轨道分别跟踪物理轴，保留外轨占位、方向、主副轴互换、同尺寸换 State、撤掉溢出、GlobalKey 移接、列表变空时的解绑。已绑定轨道按需直接订阅对应尺寸；不能一直等已卸载轴的下一条通知 |
| `packages/win_ui/lib/src/controls/tabs.dart` | 清理 show 列表及残留引用 |
| `packages/benchmarks/test/src/cores/scroll/wheel/fixture.dart` | 按真实首层竖轴识别被测 State；不把监听、绑定、初始化时间算入滑动采样 |
| `T/axes_test.dart`、`scrollbar_test.dart`、`test/src/base_widgets/data/table/table_test.dart` | 用正式 NotificationListener 重写观察夹具；保留宿主身份、方向、事件数量、布局校正不伪造 Update 的断言 |
| `docs/docs/scroll/index.md`、`S/README.md` | 更新祖先观察示例与迁移说明，删除“不会派发 SDK 通知”的旧结论；不宣传所有 SDK Scrollable 能力均已兼容 |

只读数据直接取 `n.metrics`。需要控制时，检查 `n.context` 非空且 mounted，`Scroll.maybeOf(source)` 为预期宿主。SDK 与本库混排时，排除监听器外侧已存在的 State、核对轴/焦点/实际来源，不能把 SDK Scrollable 的事件绑定给外围本库 Scroll。不得在每一笔像素事件上遍历祖先来做一般性的状态同步。

**必测**：两层和三层嵌套、两轴不重复计深、同时监听两类、监听器返回 true 后外层收不到、兄弟 Scroll 区分、SDK 混排、builder 包装、手势→惯性、滚轮、滑块、程序命令、语义操作、纯布局修正、R5、移接与卸载无残留。验证通知未造成整棵正文 rebuild；记录高频路径相对基线的耗时与工作量。

## 5. P4：Refresher 变成无绑定配置，主动操作只在 State

现状：[refresher.dart](../../../packages/core_widgets/lib/src/cores/scroll/refresh/refresher.dart) 持有可变 `_motion` 与 `show/close/_attach/_detach`；[refresh/internal.dart](../../../packages/core_widgets/lib/src/cores/scroll/refresh/internal.dart) 的 RenderObject 创建并释放 motion；State 又经 refresher 转发。正是这条反向绑定导致一个配置实例不能同时给两个 Scroll 使用。

目标签名：

```dart
// Scroll 的参数仍然只有业务请求与可选外观配置。
final Future<void> Function()? onRefresh;
final Refresher? refresher;

// ScrollState 的唯一主动命令。
Future<void> showRefresh();
void closeRefresh();
```

1. 删除 `Refresher.show/close`、运行时引用和单实例互斥绑定，`ScrollState.refresh()` 更名为 `showRefresh()`，不留两套名字。保留 movesContent、阈值、停靠距离、最大拉距、触觉、finishDelay、buildIndicator 及 `ValueListenable<RefreshSnapshot>`。默认配置应可共享，能 const 的配置使用 const；不把 gesture、请求或 ticker 放回配置。
2. 每个启用刷新的 ScrollState 按需拥有一份私有 `_RefreshMotion`。`onRefresh == null` 不读预设、不分配动画或注册手势；显式配置优先，否则仍在能读本层 State 的 context 取平台预设。相同 State 重建或修改样式只更新配置和下一次回调，不重启在途请求或丢失快照。两个 Scroll 共用同一配置时，拉距、动画、请求、关闭互不影响。
3. `_ScrollRefresh` 只向指示器/渲染层传此运行态。RenderObject 负责 attach/detach 时边缘协作、快照监听、间隙失效和绘制；更换时先退订旧对象。State 负责唯一释放；禁用/卸载先失效旧请求与回调、断开监听，再释放计时器和 ticker，防双 dispose、在 build 中通知旧节点或在 GlobalKey 重挂时误关新实例。若保留现有 RenderObject 生命周期，应先说明如何做到单一所有者，不能两端都 dispose。
4. `showRefresh()` 直接返回在途 Future，避免 async 包装改变身份。同步重入、手势和按钮并发只发一次业务请求；先登记再执行回调。禁用、未就绪、阈值无效或已销毁时安全完成。保留现有停靠、完成展示及异常传播语义，不把 finishDelay 或收起动画当作额外网络等待。
5. `closeRefresh()` 只提前收起，不取消业务 Future；多次关闭幂等。收起后允许新请求，旧 Future 仍按原请求成功或抛错，迟到的完成不能覆盖新状态。保留手势阈值、取消、反向拉回、iOS 让位、Android 悬浮、触觉和 reverse 限制，不因接入官方通知触发二次刷新。
6. 迁移 `T/refresh_test.dart`、`state_test.dart`、`box/single_test.dart`、`refresh/{android,ios}_test.dart`。原“第二列表绑定抛错”改成两宿主共用配置的并发隔离测试，这是明确改变的配置契约，不得只删断言。保留同 Future、同步重入、关闭后迟到异常、禁用、换预设、卸载场景。
7. 修改 `docs/lib/examples/scroll/refresh.dart`：按钮持有稳定 GlobalKey，不再为调用 show 而手动创建平台配置。同步 `docs/docs/scroll/more.md`、`example/lib/src/pages/refresh.dart`、`S/README.md`、Components/Scroll 文档注释及 `docs/test/scroll_test.dart`。不可批量改名文件管理器、进程监视器等无关的 refresh()。

## 6. P5：预取预算归各虚拟段，视口只调度

### 6.1 参数归属

移除 `Scroll` 和内部 `VirtualViewport` 的全局 `scrollCacheExtent` 配置与透传。继续复用 SDK 的 `ScrollCacheExtent` 类型和现有参数名，避免为同一概念再造枚举。推荐非空默认 `const .pixels(250)`；历史 null/省略迁移为省略。

| 入口 | 目标 |
| --- | --- |
| `VirtualList.builder / .recycler / .separated` | 各自可传 `scrollCacheExtent` |
| `VirtualGrid.builder / .recycler`、`VirtualMasonry.builder / .recycler` | 同上，共 7 个按需构造 |
| 三类常驻 `children` 构造、普通 Widget、Scroll、VirtualPadding | 不新增预取参数。常驻内容照常挂载；Padding 只转交内段策略与几何 |
| `maxRecycledItems / itemType / addAutomaticKeepAlives` | 子树离窗后如何复用、保活，与提前准备多少像素是不同问题，不改含义 |

`.pixels(0)` 表示不预取，`.pixels(n)` 为前后各 n 逻辑像素，`.viewport(k)` 为前后各 k 倍**实际视口主轴长度**。不是屏幕高、外部最大约束、段自身高度或扣掉前置段后的剩余距离。builder 固定留白已缩小窗口，随内容移动的 VirtualPadding 不再缩小整个滚动视口。值和换算结果必须非负、有限；有限主轴预算是懒段前提，不回退全量。短内容收缩、窗口变宽/变矮要按最终尺寸重算并收敛。

### 6.2 不能只搬构造参数

现有 [virtual/viewport.dart](../../../packages/core_widgets/lib/src/cores/scroll/virtual/viewport.dart) 用同一个 `_cache` 做段查找、平移快路、约束和语义；[render.dart](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/render.dart) 根据它计算缓存窗口和惯性偏置。只把数值搬到列表，会漏掉“段本身未进屏，但已经进入自己的预取区”的条目。

1. 数据流：`VirtualItems → LazyItems.create/updateRenderObject → RenderVirtualItems → VirtualSegment` 提供该段配置；`_RenderVirtualPadding`（含 listen、多层）及基准代理透传。按实际渲染段识别，不依靠直接 Widget 类型。`VirtualConstraints.cache` 保留为该段解析后的像素预算，下游行、网格、瀑布流共享。预算变化标记对应窗口和目录失效，不把缓存加入会重置行高的几何 spec；不清除已测宽度、行高、业务 Key、回收池和选择。
2. 对主轴窗口 `[x, x+v)` 与区段 `[sᵢ,eᵢ)`，预算 `cᵢ`，候选条件是 `sᵢ < x+v+cᵢ && eᵢ > x-cᵢ`。沿用当前逻辑坐标、间距、间隙和空段规则。举例：窗口 [0,300)，A 在 [400,500) 且 c=0，不挂载；B 在 [500,800) 且 c=240，应准备落在 [500,540) 的部分。**不能在 A 处提前停止，也不能替 A 用 B 的预算。**
3. 优先保留单段、等预算的现有快速路径和 [SegmentIndex](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/segment_index.dart) 前缀反查。异预算必须能跳过大段无关兄弟，不能滚动每帧遍历全部段或按全局最大值线性扫描。先用工作量探针验证最小实现；若需要辅助索引，可仅在异预算时按块维护长度 L、相对最早 `s−c`、最晚 `e+c`，合并时右块坐标加左块 L；整块无交集即跳过，叶子再精确判断。长度或预算单点变化局部更新，只有目录结构或实际倍数基准变化才重建必要数据。不要为普通内容或每一业务行建额外树。
4. `_onScroll`、`_updateWindow` 和 `canPan` 使用同一候选语义。工作集=新候选 ∪ 上轮活跃 ∪ 脏段/显式定位段；离窗要释放，远跳不得逐段预建。`_layoutSlot` 按段给缓存；自然尺寸首测只允许为确定真实可见几何所需的探测，不能把 cache=0 的离窗项常态挂载。纯横移不重新构建纵向窗口。预算刚缩小或放大时即便没有滚动也要重新判窗。
5. 绘制、命中仍只查实际可见区；`describeSemanticsClip`、`_visitBody`、选区和保活必须区分可见、预取、常驻与停放。按 child/段裁语义，避免把大预算扩散给零预算邻段；常驻内容保留既有可访问性范围，不借语义强制 build 离窗懒行。测试反向遍历、段顺序、空段、分隔符业务序号与读屏显露。
6. 同时修 R3：`LazyItems.updateRenderObject → scheduleLayoutCallback` 不等于所有宽度证据失效。把窗口刷新和几何失效分开；保持已测离窗峰值，按数据身份、尺寸约束、变更范围或重测处理真正失效。删除/缩窄峰值要能收回，不能只做永久 max；未知行不预建，不能为了最大值为全部业务行分配对象或扫描数据。换缓存、jumpToIndex、相同内容重建不应把 X 归零。

### 6.3 调用方逐个确认

| 位置 | 迁移/验收 |
| --- | --- |
| `C/cores/editable/state.dart` | `Editable.cacheExtent` 默认 500 保持；在 `_lineItems` 创建的 VirtualList.recycler 上传 `.pixels(cacheExtent)`，更新 `_linesKey` 的类型和比较项。仅修改缓存、行数不变也应更新，避免旧 widget 被复用 |
| `C/widgets/page_view.dart` | 把原 `allowImplicitScrolling` 推导的 `.viewport(1 或 0)` 给内部 VirtualList.builder，而非 Scroll。带/不带 VirtualPadding 均测，保留相邻页焦点规则 |
| `C/base_widgets/data/tree/tree.dart` | 两倍 rowHeight 传给对应 builder；行高变化后预算同步。表格自己维护的行高索引不是此缓存，不迁移 |
| `docs/lib/examples/scroll/performance.dart` | 只改自有实现一侧，官方 ListView/GridView 参数照旧，确认两端 250px 预算等价 |
| `packages/benchmarks/test/src/cores/scroll/virtual/fixture.dart`、`sliver/internal/builder_performance_test.dart` | 仅改本库侧；`_RenderCoreSegment`、`_TimedBox` 透传段策略，不能让计时包装导致参数失效。不要改 SDK 对照或无关 div 基准 |
| `T/parameters_test.dart`、`semantics_test.dart`、`virtual/**`、`test/src/cores/selection/{box,core,docs}` | 原来给整个 Scroll 传值的夹具，把值传到真正需要的每个懒段；常驻场景去掉无效参数。核实 tooltip 等 SDK 用法，不可全仓机械替换 |

**验收**：240 高窗口、行高 50，零缓存/默认/一屏首建仍为 5/10/10，正向反向都测；不再断言已删除的 viewport 字段。补三种懒段混排、不同预算跳过中间零预算段、跨一万普通兄弟的大预算远段、滚回释放、嵌套 VirtualPadding.listen、动态预算 0→一屏→0、横排、builder 扣边距、零尺寸、非法值、R3、纯横移无额外 build。沿用 `T/virtual/work_test.dart`、`segments_test.dart` 和 `internal/segment_index_test.dart` 的访问量和构建数证据。记录每次采样的候选访问数及 build/layout 数，不只报总耗时。

## 7. P6：另外三处边界回归，按职责修正

- **R2 锁轴接力**：`position.dart → _resolve` 目前按祖先是否存在同方向 position 查找。正文手势还要判断该祖先是否允许接收该拖动方向：`scrollAxis == null` 或明确指定的轴匹配。交叉轴有行程不等于有正文拖动权限。不合格时继续找更外层合格祖先；滚轮、键盘、滚动条、程序显露不套此限制。保留起手接力、途中不换层、惯性归属和连续滚轮 500ms 规则。
- **R6 显露坐标系**：`state.dart → _buildViewport` 先包 builder 再包副轴端口，导致 getOffsetToReveal 按外框而非实际裁剪窗口计算。优先让副轴端口贴住真实 viewport，builder 在两轴外，`_viewKey` 仍直接包 VirtualViewport；或基于实际内框统一变换。固定留白仍能接收预期的滚轮、悬停和轨道输入。验证 builder context、命中、两轴语义、Scroll.reveal、ensureVisible、嵌套 padding 与焦点，不能为修坐标破坏 P3 深度。
- **R8 分页**：`PageDriver.animateToPage` 当前一次把目标页换成旧像素，换宽只校正当前位置。由 PageView 记录本视口目标页和进度，变尺寸/比例时按新 extent 重算起点和终点，保留剩余时间和请求身份；用户接管要真正取消，不能让旧 ticker、旧完成回调再写位置。单测中途变宽、变窄、共享不同宽视口、零宽恢复、滑动接管、释放及一次 Future 完成。Scroll 不接收页码或分页回调。

## 8. P7：验证、文档和交付

### 每阶段的完成条件

- [ ] P0：记录分支、HEAD、未提交边界、当前公开签名；把 R1–R8 和对照落实到测试，报告可复现/已修/受阻，不伪造红测。
- [ ] P1：Select、ComboBox 首帧与二次尺寸调整通过；无 Scroll.adjust 链路。
- [ ] P2：内部校正不在业务公开面；按轴监听、原子 XY、锚点和存储通过，R1/R4/R7 通过。
- [ ] P3：删除 Observer 并迁完调用点；官方事件类型、depth、来源、时序、R5 和订阅释放通过。
- [ ] P4：只有 State 能主动刷新；同一配置共用、同请求重入、关闭和迟到结果通过。
- [ ] P5：缓存只在具体懒段；R3、重建、语义、选择、复杂度和基准等价通过。
- [ ] P6：R2/R6/R8 通过，复跑前面受影响的通知、显露、滑动、缓存和分页测试。
- [ ] P7：公开面、静态分析、预览、各工程回归、必要的性能对照、提交范围和清理均有记录。

每步先告诉用户将改什么、删什么、为什么；完成后记录“改动路径 / 公开签名变化 / 测试命令、耗时与结果 / 尚未验证或冲突”。阶段之间保持可编译；有依赖的测试可以先落在同一工作批次，但不能用删除断言把中间态交付。并行修改文件只做小范围修改；禁止覆盖或夹带别的会话改动。

### 复查命令与范围

以下是检索入口，不是机械替换脚本。历史计划、SDK 对照、业务同名方法要人工分类。保留计划本身与历史文档，不为让 rg 归零而修改历史记录。

```powershell
rg -n '\bScrollObserver\b|\bScrollBindings\b|\bScrollDriver\b|\bVirtualListController\b' packages docs/docs docs/lib example
rg -n 'scrollCacheExtent|\badjust:|\bcorrectBy\(|\bcorrectLayoutBy\(' packages docs/lib example
rg -n 'refresher\.(show|close)|Refresher\.(show|close)|state\.refresh\(|showRefresh\(|closeRefresh\(' packages docs/docs docs/lib example
rg -n 'ScrollMetricsNotification|Scroll(Update|Start|End)?Notification|NotificationListener' packages docs/docs
git diff --check
```

- 公开 API 探针只通过 `package:core_widgets/cores.dart`、`flutter_widgets.dart` 及需要的品牌公开入口导入：正例覆盖上方目标用法；隔离负例逐一确认旧 Scroll 参数、Observer、State.correctBy、Refresher.show/close 和 State.refresh 无法调用。负例不要留在正常分析目录。不能只检查导出字符串，需核对公开基类、扩展、typedef 和回调。
- 首先在 `packages/core_widgets` 按文件、必要时按 `--plain-name` 运行 `flutter test --no-pub --concurrency=1 test/src/cores/scroll/state_test.dart` 等对应子集；覆盖上文指定文件以及 `nested`、`internal/wheel_handoff_test.dart`、`scrollbar_binding_test.dart`、选区/自动滚动、树、表格、编辑器、分页、Scaffold。随后测 Material2 Dialog、WinUI ScrollFrame/ComboBox/Tabs、docs 滚动示例和 example。以当前目录已有文件为准。
- 严格遵守 AGENTS：单个测试子集上限 10 秒。启动时记录 PID、启动时间和命令行；超时只结束重新确认属于本任务的进程树，复查 flutter_tester 并告知。编译超时、用例超时、断言失败分别记；先拆分或优化，不能靠放宽上限。并行编译冲突可在 `D:\.temp\<任务id>` 建隔离副本，用后只清自己的目录、不加 -Force。
- 这是底层跨包改动。子集通过后按项目规范跑静态分析及常规全量，核对 core_widgets、material2_ui 及其 example、win_ui 及其 example、根 example、docs；benchmarks 独立分析并在获准的资源范围内单列验证。对照相同数据、窗口、预算、平台与模式，分别报布局次数、帧均值/最大值和工作量；不拿 debug 无头耗时代替真机结论。未执行须说明。
- 同步 `S/README.md`、`docs/docs/scroll/{index,more,virtual,performance,two-axis}.md`、业务示例和 API 注释。只在 docs 目录按需执行 `dart run tool/previews.dart --write` 后执行 `dart run tool/previews.dart --check`；核对生成差异，不夹带无关改动。Dart、测试、示例、文档代码块遵守可推断类型时点简写。
- 提交前按文件核对工作区与索引。按仓库的中文 Conventional Commits 风格提交本轮已验证的范围，破坏性改动明确列出迁移方式；未验证项不能标为已通过。最后给出 R1–R8 对照表、最终 API、各包测试证据、尚存风险和提交号。
