# Scroll 重构执行计划：一个入口、两种视口、分段混排

**状态：P0–P6 已验收，P7 已执行。滚动相关回归通过，全仓仍有两项非滚动失败，详见文末。** 当前仓库基线 `44e56e4b`，只读参照 `D:\project\my-project\el` 的 `91f51a72c`。下文的行数统计是源码事实；开发量是估算，性能门槛是验收目标，不是跑分。

后续接手人先读本文件和当时生效的 AGENTS.md，再看工作树和执行记录。从第一个未验收阶段开始，**按 P0 → P7 串行执行**。不按日期猜进度，不以代码已写代替验收。前一份[手势与滚动独立计划](../core-input-scroll/README.md)保留作为历史资料；本次单轴 Scroll 的入口、视口数量和控制方式以本文件为准，不重开手势引擎重写。

**结论**：入口分派是常数成本，List 需要的是按位置找到直接成员的索引，而不是在入口先扫描一遍类型。保留虚拟段自己的挂载与回收，预估混排部分改写 **630–980 行生产 Dart**；包括状态和调用方的总量见第 5 节。真正的风险是离窗唤醒、跨段纠偏和状态身份，而不是 `Object` 判断。

## 1. 已确定的边界

| 事项 | 实施合同 |
|---|---|
| 入口 | `Scroll extends StatefulWidget`，只有 `const Scroll({super.key, required this.child, …})`，`final Object child`。只分 `Widget` 与 `List<Widget>`，除此之外给出含实际类型的参数错误。 |
| 单个 Widget | 走 `SingleScrollViewport` → `_RenderSingleScrollViewport`。正文主轴自由、交叉轴保留父约束，按内容在父约束内收缩。保留内在尺寸、dry layout、裁剪、反向和显露。**忽略 spacing**，不为其插空、不改变尺寸、不因其变化要求重排。 |
| List | 不论为空、只有一项、纯普通项、纯虚拟段还是混排，全部走 `VirtualViewport` → `_RenderVirtualViewport`。插入或移除最后一个虚拟段不更换视口，不合并相邻普通项为新 Widget。 |
| 两种 RenderObject 的含义 | 仅有两种**根内容视口**。一个 Scroll 实例同一时刻只有一个视口、一条主轴位置和一份输入／运动生命周期。保留业务盒、重绘边界、虚拟段自身的 RenderBox；它们不是嵌套滚动视口，不持有独立 pixels 或时钟。 |
| 间距 | 保留 `spacing`，默认 0。仅 List 要求非负有限数；只分隔相邻参与流的直接成员，首尾不加，段内由 List/Grid/Masonry 自己处理。`padding` 属于整块内容，随正文滚动。 |
| 交互 | 移除 `Scroll.controller`。公开 `ScrollState`，父级可用稳定的 `GlobalKey<ScrollState>`；后代通过 `Scroll.of/maybeOf` 非订阅读取。无需外部操作就无需业务 Key。 |
| 不做 | 不在入口加 `is Virtual`、`any`、模式枚举或第三套布局；不保留 `Scroll.single` / `Scroll.virtual` / `children:` / `segments:` 的单轴兼容入口；不把 List 塞进 Column 或整包改成 VirtualList；不复制 el 的全局扁平挂载引擎、不引入 SDK Sliver、第二套物理或平台分支。 |

**控制器范围（2026-12-29 用户核准）**：保留现有可选 `VirtualListController`，不另造控制器。其职责止于一个 builder/recycler 列表的局部行号、插删锚点和取消；不持有像素、不启动第二套动画。多个列表都可能有第 20 行，头部、广告或网格变化不应改业务行号。`ScrollState` 独占对外的视口操作，不增加含义不明的全局 `jumpToIndex`。`PageDriver`、双轴的横纵控制及编辑器对外约定不在本次删除范围。不新增控制器；变更须先改计划。

### 1.1 目标调用

```dart
// 作为页面 State 的字段长期持有，不能在 build 里重新创建。
final scrollKey = GlobalKey<ScrollState>();
final rows = VirtualListController(); // 仅在需要业务行定位时提供。

// 普通内容；即使外部统一下发 spacing，也不会进入正文内部排版。
final single = Scroll(child: form);

// 一个虚拟段也必须放在 List 里。
final mixed = Scroll(
  key: scrollKey,
  padding: const .all(16),
  spacing: 12,
  child: <Widget>[
    header,
    VirtualList.builder(
      controller: rows,
      itemCount: 100000,
      itemExtent: 48,
      spacing: 8,
      itemBuilder: buildRow,
    ),
    footer,
  ],
);

// 三个独立使用位置：父级、Scroll 正文后代、指定列表。
scrollKey.currentState?.jumpTo(120);
Scroll.of(context).stop();
await rows.jumpToIndex(89999, alignment: .5);
```

- `Object` 不给列表字面量提供 Widget 上下文。明确使用 `<Widget>[]` 表示空列表，接受实际类型满足 `List<Widget>` 的子类型；不把任意 `Iterable`、`List<dynamic>` 或错误元素静默复制／过滤。迁移可空单正文时，用空盒显式表达空内容并保持旧最小尺寸，不把空盒换成撑满的空列表。
- `VirtualList` 本身也是 Widget。直接传给单正文入口不自动升格；当需要虚拟约束的渲染段收到普通约束时，在协议边界给出“请放入 `child: <Widget>[…]`”的诊断。普通 `Padding` 不能替代 `VirtualPadding`。不递归解析 Widget 树，不根据运行时类名猜测。
- `Scroll` 仍支持原有方向、reverse、物理、滚动条、刷新、输入、恢复、`adjust`、`pinToEnd`、`viewportDecorator` 等配置。`center`、`anchor`、`paintOrder`、`shrinkWrap`、`scrollCacheExtent`、`semanticChildCount` 属于 List；单正文不因此切换视口。List 保留缓存默认 250 逻辑像素、支持 0 及视口倍数；显式 center 必须唯一、与 shrinkWrap 互斥，anchor 在 [0,1] 内，反向下拉刷新仍不支持。

## 2. 旧 el 的混排原理及取舍

以下文件相对 `D:\project\my-project\el\packages\el_ui\lib\src\cores\scroll`，行号对应上面的只读基线。旧入口本身是 `ElScrollView(children: …)`，不是这次提议的两种入口；借鉴的是它的 **List 内部算法**。

| 证据 | 旧实现实际做法 |
|---|---|
| `spec/segment_resolver.dart:9`、`spec/segment_spec.dart:128` | 依次把每个普通 Widget 记为一个 `StaticSegment`，占一个 item、一行、始终挂载。直接的 LayoutView 按声明成为 Linear 或 Grid 段；是否 builder 决定挂载策略。不是把相邻普通项合包。 |
| `plan/segment_plan.dart:14`、`virtual/item/flat_segment_item_list.dart:11` | 记录各段 item 起点、行起点、列数和累计间距。网格一行多项；没有网格时行号等于扁平项号。扁平列表是按需访问的视图，不是预先构建全部 Widget。 |
| `plan/segment_extent_index.dart:13,248`、`virtual/virtual_extent_index.dart:102` | 两层尺寸索引：上层维护段总长，段内固定行高按算术计算，自然高度按估值和实测维护 Fenwick 树（树状数组）。间距单独记账。像素先定段，再找局部行，再换算成条目。 |
| `virtual/host/scroll_view_state.dart:2815,2931`、`virtual/mount/scroll_mount.dart:7,699` | 可见窗口向两侧扩缓存，合并常驻、显式保活、选区和吸顶等范围；相邻窗口按差集挂卸。全常驻时，窗口移动不触发挂载更新。 |
| `virtual/render/render_virtual_viewport.dart:335,1368,1536,2251` | 以行尾大于窗口起点、行首小于窗口终点为相交条件。连续行中选稳定实测锚，锚前倒排、锚后顺排，减少新测高度造成的跳动。可用时按索引访问可见候选。 |
| `plan/segment_diff.dart:88`、`plan/segment_extent_index.dart:83` | 按身份和结构配对，受影响区间重映射实测值，不能因一次尾插清空所有度量。 |

**不照搬的理由**：

1. 旧版把各段条目的 RenderBox 接入同一个全局挂载表，需要专用 Element、slot、Key 迁移和分段 context 桥。当前项目已由 [RenderVirtualItems](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/render.dart#L66) 管理各段窗口、builder/recycler、定位和选区，没必要再做一次。瀑布流的可见项还可能不连续，不应该被强制折成全局整行。
2. 旧版 `rowAtContentOffset` 在段二分内再查树状数组前缀，通用上界为 `O(log² S + log R)`（S 段、目标段 R 行）；`mountedRanges` 在重算挂载时枚举常驻段，某些绘制条件也会退回遍历已挂载项。不能据此声称旧实现所有路径都是对数级。
3. 旧版自然高度索引按行数预分配多张数组。当前 [ExtentIndex](../../../packages/core_widgets/lib/src/foundation/extent_index.dart) 按实测偏差稀疏记录，更适合超长列表。保留它和 [rows.dart](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/rows.dart)，不要让外层复制一份业务行表。

**源码行数（含空行、注释）**：旧版 `spec/*` 305 行、`plan/*` 1,121 行、`virtual_extent_index.dart` 706 行、`flat_segment_item_list.dart` 74 行，共 **2,206 行**；`scroll_mount.dart` 另有 **1,078 行**。这 3,284 行还未含旧视口和宿主，不能当成本项目所需新增量。当前 `virtual/` 共 2,910 行，其中 `virtual/viewport.dart` 412 行；`box/multi.dart` 234 行、`box/single.dart` 100 行。重构的重点是两套多项视口的重叠处，而不是重写现有 2,498 行段内实现。

## 3. 目标算法：外层按直接成员索引，段内自行开窗

当前 [VirtualViewport](../../../packages/core_widgets/lib/src/cores/scroll/virtual/viewport.dart#L279) 已能区分普通盒和 `VirtualSegment`，也已有 `VirtualConstraints`、`canPan` 及 `correction`。问题在于 [滚动通知](../../../packages/core_widgets/lib/src/cores/scroll/virtual/viewport.dart#L179)、布局循环、[绘制／命中／语义](../../../packages/core_widgets/lib/src/cores/scroll/virtual/viewport.dart#L362) 都可能遍历所有直接成员。新实现把 旧版可见区定位（`44e56e4b:packages/core_widgets/lib/src/cores/scroll/box/multi.dart:129`） 融进同一个复杂视口，用**段目录**消除这个开销。

### 3.1 挂载与身份

- `Scroll.build` 只看最外层类型。List 交给同一个多子 RenderObjectWidget；直接成员各占一个稳定插槽，顺序就是声明顺序。按插入、移除、移动和直接渲染子项替换维护目录；滚动期间不枚举 Widget 列表，不在每帧构造槽表。
- 将旧多项路径的重绘隔离和语义索引合为一个薄插槽边界，复用 `ItemBoundary` 已有做法。按实际渲染子项是否实现 [VirtualSegment](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/layout.dart#L28) 决定转交普通或虚拟约束。普通盒有独立重绘边界；虚拟段不被当成普通行再编号或强制建大图层。边界转交 `canPan`、校正、尺寸变化和显露请求；`VirtualPadding` 同样透传。它不是第三个滚动视口。
- 按原始 key 解析 center；外层槽使用派生局部 Key，不重复挂同一 GlobalKey。依靠框架 diff 保住同父 keyed Element；无 key 按位置，不许编造跨重排身份。目录只缓存布局信息，dirty 槽在自身标脏时登记；卸载要清理旧引用、待定位及可见集合。刷新指示器和滚动条不进业务目录。
- 普通项全部常驻，第一次必须测量，不能把“只画可见项”说成懒构建。`VirtualList/Grid/Masonry(children: …)` 保持原常驻策略；builder、recycler、separated 继续使用原各段的 Element、保活、回收池和分隔符规则。根视口只知道段的范围和协议，不读取段内所有业务类型。

### 3.2 段目录与区间查询

设 S 为直接成员数，N 为全部虚拟业务项数，K 为与可见／缓存区间相交的直接成员数，W 为这些段内部的活跃条目数。普通项与虚拟段各占一条目录记录，不按 N 分配。字段至少包括槽引用、顺序、主轴长度、前置间距、计数、旧局部偏移、测量有效性；Key、脏集合和缓存窗口只在相关变化时更新。

1. **一维逻辑坐标。** 每项 `span[i] = gapBefore[i] + extent[i]`。天然零高的普通项仍占一个成员，延续原多项测试；空虚拟数据段没有行且无自身占位时不生成多余间距，显式非零 VirtualPadding 保留。首个有效成员前不加 spacing。结构或空段资格改变时重算受影响边界。常规方向下：
   ```text
   prefix(i) = sum(span[0 .. i))
   start(i)  = leadingPadding + prefix(i) + gapBefore[i]
   end(i)    = start(i) + extent[i]
   total     = leadingPadding + prefix(S) + trailingPadding
   ```
   段内 spacing 已包含在 extent 中，外层不再乘行数。刷新让位单独进入投影和范围，不写入成员长度。
2. **目录结构。** 在 `virtual/internal/segment_index.dart` 放内部纯几何类。直接成员已全部有槽，采用紧凑数值数组存段长前缀树，线性建树，更新一个 span 与查询前缀各 `O(log S)`。反查用树内按位下降，禁止在外层二分循环里反复调用 `prefix`。完全等距时从同一目录派生 stride，算术定位后用实测边界修正舍入；不因有无虚拟段另建视口。段内仍用原稀疏索引，不改表格共享的 `ExtentIndex` 语义。
3. **半开窗口。** 可见范围 `[x, x + V)`，缓存范围 `[x - cache, x + V + cache)`。找首个 `end > 左界`，到首个 `start >= 右界` 为止；校验零长度、间隙、越界和浮点贴边。命中纯间隙时不能把点击交给邻项。只查询一次起点，随后用已知 span 顺序累加，不为每个可见项重查前缀。离屏常驻项的显露和坐标变换可单独查前缀。
4. **尺寸约束。** 普通盒沿主轴自由、交叉轴有界则按扣除 padding 后撑满；有界 List 默认填满。全部常驻且无界时按实测收缩，保留原多项 dry layout；不得为了 dry layout 调 builder。懒段要有有限交叉轴和可确定的窗口，主轴无界且无法确定有限窗口时给出明确约束诊断，不偷偷全量挂载。有界 shrinkWrap 下短内容收缩、长内容只测到覆盖窗口；旧 el 的 shrinkWrap 强制挂全部不沿用。
5. **方向和中心。** 先统一成声明序的逻辑坐标。无 center 时 B=0；显式 center 时 B 为该段逻辑起点。无刷新时 `o = B - anchor × V`，`x = o + pixels`，合法范围 `[min(0, -o), max(0, total - V - o)]`。中心前段反向生长，局部位置为 `end(i) - (x + V)`；其余为 `x - start(i)`。reverse、RTL 在物理投影时处理一次。刷新让位复用现有前后两侧规则，不颠倒用户的声明顺序。

### 3.3 帧内工作与纠偏

| 触发 | 本次允许做的工作 | 不允许做的工作 |
|---|---|---|
| 首挂、整体换序、约束换代 | 建目录，测普通成员和常驻段；定长懒段算总长，自然懒段可先报估值，进入缓存后用实测校准。保持旧段身份，宽度、列数变化只失效相关度量。 | 遍历 N 个 itemType、为每个业务条目建槽、将远处懒段当全量内容。 |
| 缓存覆盖下的位移 | 只查询窗口及参与该窗口的虚拟段。`canPan` 使用**本段自上次实际布局起**的局部位移，不能用另一个段的布局时刻清零。可直接平移时只更新绘制、命中、语义和必要观察。 | 调 `ScrollState.setState`、遍历全子链、重排常驻项、逐项改写全目录坐标。 |
| 缓存越界、方向切换、远跳 | 处理旧缓存退出段、新缓存进入段、仍活跃但需补窗的段、脏段及显式定位目标的并集。退出段收到一次离窗更新以释放／停放条目。跨很远时不遍历新旧窗口之间的空程。 | 只处理进入项而留下旧缓存；为找到新窗口逐段从头 layout；因某段越界重测所有正文。 |
| 业务变高、插删、选区变化 | 仅脏段修正高度和前缀，重新查受影响窗口；段内沿用 `_advance`、`_layoutWindow` 和实际条目保活。结构变化允许重建外层目录，滚动本身不允许。 | 在 paint 中补建 Widget；用帧尾 `jumpTo` 掩盖错位；只凭列表实例相同忽略渲染子项单独变高。 |

具体顺序：

1. 以稳定可见项记录 `(段身份, 段内锚点, 相对视口位置)`，同时记录旧原点、尾部贴靠、待显露目标和输入代次。先应用结构更新，再计算初始缓存窗口。键控重排按原身份重找；锚点被删优先后继，否则前驱。显式远跳放弃旧阅读锚。
2. 视口给相交的虚拟段传 `VirtualConstraints`，保留 `precedingScrollExtent`、cache、交叉轴和实际方向。普通盒给 `BoxConstraints`。离窗懒段仅保留必要的测量和保活信息；首次尚未进窗的自然高度段可用估值而不探测每一段的第 0 项。越界重测时只对新进入或失效的单元补测；瀑布流沿用按列的不连续集合。
3. 段内只报告自身锚点偏差，外层**只加锚段之前的长度变化与原点差**，两层不能重复补偿。以旧快照为基线，逻辑目标为 `pLive + Δ(段起点 - 原点) + 段内修正`，中心前段按相反方向换算。示例：旧位置 100，本帧惯性 +12，上方变高 20，结果 132，不是 120 或 152。若 center 之前增加 20 且锚点、原点一起移 20，外层修正为 0。
4. 有效定位请求优先，其次遵守拖条／刷新／越界约束、原本贴尾且 `pinToEnd`、稳定阅读锚、最终合法范围。按最新实测重新查窗口，缺口只补新增项；复用现有有限收敛保护，异常必须报告触发段和范围，不提交带空洞的“成功帧”。正常场景目标初算后最多两次补算，退化样本单列并验证能终止。
5. 最终一次性发布一致的总长、像素、窗口和几何。`paint`、`hitTestChildren`、`paintsChild`、`applyPaintTransform`、`getOffsetToReveal`、语义、选区与 IME 读取同一逻辑投影。绘制遵守 paintOrder，命中顺序相反，语义按文档序；预取不截获点击，语义允许缓存遍历但首个可见业务序号不计预取。
6. 语义序号使用直接成员的业务计数前缀叠加局部序号。普通项计 1，空表计 0，分隔符、刷新器和 padding 不重复计数。`addSemanticIndexes: false` 不替业务补写索引，显式 `semanticChildCount` 优先。两段都从局部 0 开始不能使读屏序号倒退。变更前缀只更新相关语义，不触发所有已挂载内容重建。

### 3.4 性能合同

- 首次外层建表 `O(S)`，另加真实常驻布局、各虚拟段估算和当前窗口工作；常驻本身不是 O(1)。目录空间 `O(S)`，不因一个 builder 声明十亿行而增加十亿条记录。
- 仅位移时，外层正常查询与遍历目标为等距 `O(1 + K)`、异高 `O(log S + K)`；活跃段内部的 W 和新进出工作另计。单段长度更新 `O(log S)`，连续几何顺序走游标。长串零尺寸项、结构重建、宽度换代及非连续瀑布流另列成本，不混入普通滑动指标。
- 普通 10,000 项后追加一个 VirtualList 不应导致每帧访问 10,001 项。必须同时记录**候选访问数、实际绘制数、布局数、业务 build 数**，只看屏幕结果或最后调用 paint 的数量都不足以证明优化有效。

## 4. ScrollState 与控制边界

### 4.1 生命周期和读取

- 从 [internal/host.dart](../../../packages/core_widgets/lib/src/cores/scroll/internal/host.dart#L68) 提取可共用的宿主生命周期逻辑。`ScrollState` 直接管理自己的主轴位置、时钟、输入、焦点、恢复、观察绑定和刷新，不能在 Stateful Scroll 里面再套一份有状态 ScrollHost 管同一条轴。分页、双轴和需要独立轴绑定的编辑器复用相同宿主逻辑，不复制第二份手势识别或物理。
- State 的交互直达同一 [ScrollHostPosition](../../../packages/core_widgets/lib/src/cores/scroll/position.dart#L199)。单轴业务不再创建、attach 或 dispose ScrollDriver；仅现有底层位置和滚动条协议所需的内部绑定留在宿主内部，不新增公开 driver、隐式上级控制器或双向镜像。滚动条、刷新、键盘、拖动、滚轮、程序定位写同一像素出口。
- `Scroll.of(context)` / `Scroll.maybeOf(context)` 参考 [Popup.maybeOf](../../../packages/core_widgets/lib/src/cores/popup/popup.dart#L299)，通过 `getInheritedWidgetOfExactType` 读最近的 ScrollState，不注册依赖；未找到分别抛有定位信息的 FlutterError／返回 null。只下发稳定 State 引用，不把逐帧快照放到 InheritedWidget。现有 `ScrollScope.maybeOf(axis:)`、跨层 reveal、双轴位置和 `ScrollObserver` 保持各自语义，不将 axis 过滤误改为只查最近一层。
- 同 key 更新、List 增删虚拟段、切换滚动条／physics 不重置主轴位置。Widget ↔ List 只换内容视口，不换 State 或像素监听通道；终止旧内容未完成定位，按新范围纠正偏移。轴向改变先结束旧运动并重测，不能让旧 tick 写新轴。卸载时取消输入、Ticker、延迟回调和未完成定位，移除监听，释放仅由本宿主持有的对象。
- 构造参数承接 `initialPixels`（默认 0、有限）和 `keepOffset`（默认 true）；初次恢复优先级为 restoration、有效 PageStorage、初始值。首次布局完成后钳制，重建不重放 initialPixels。GlobalKey 与 PageStorageKey 需要同时使用时，后者放在稳定的上级 KeyedSubtree，不能给同一 Widget 两个 key。

### 4.2 目标接口与通知

| 公开面 | 行为 |
|---|---|
| `jumpTo`、`jumpBy`、`stop` | 立即定位／按逻辑增量定位／终止运动。无效数值忽略；未测量不排延迟命令，初值走 initialPixels。 |
| `animateTo`、`animateBy` | 复用已有 duration、curve 与打断行为，零时长等同直接定位。新命令、用户接管或卸载后原 Future 必须完成。 |
| `scrollToStart`、`scrollToEnd` | 以真实 min / max 为目标，不假设起点是 0；默认立即，提供 duration 时走同一动画。 |
| `ensureVisible` | 接收已挂载后代的 BuildContext，沿本轴显露，保留 alignment／最短位移语义。跨层仍用 `ScrollScope.reveal`；未挂载业务行走段内定位。 |
| `refresh`、`closeRefresh` | 委托当前绑定的 Refresher.show / close，无刷新器时空操作。重复触发沿用当前 Future；更换预设或卸载不重复请求。 |
| 即时属性 | `offset`、`velocity`、`hasDimensions`、`viewportDimension`、`minScrollExtent`、`maxScrollExtent`、`extentBefore`、`extentAfter`、`atEdge`、`outOfRange` 和方向。派生量直接计算，不逐个维护通知器。 |
| 只读监听 | `offsetListenable: ValueListenable<double>`、`isScrolling: ValueListenable<bool>`、`motion: ValueListenable<ScrollMotion>`、`dimensions: ValueListenable<ScrollDimensions?>`。尺寸未就绪为 null，之后包含 viewport、min、max，按值去重。 |

内部用 `ValueNotifier` 或现有位置对象提供只读监听，State 生命周期内引用稳定。位置只有一份可写值；业务不能直接修改 notifier.value 绕过运动仲裁。区分三种时序：

1. 真实输入和程序位移更新渲染位置；偏移未变不重复通知。单次 motion 切换只更新相应通道，drag → fling 不插入一次虚假的停止。
2. 布局内 `correctBy`、范围钳制和锚点补偿同步对渲染生效，给业务的最终尺寸／偏移在帧尾合并、去重并检查挂载代次，不在布局中引发 widget rebuild，不伪装成额外输入、滚轮或两笔 `onScroll`。
3. 业务主动监听某个通道只影响该监听者；仅调用 `Scroll.of` 的后代和 Scroll 根在纯位移时 build 增量均为 0。

### 4.3 段内命令

沿用 [VirtualListController](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/controller.dart)：`jumpToIndex`、`notifyItemsInserted`、`notifyItemsRemoved`、`cancel`、`isAttached`。不扩展为像素控制器，不为普通列表、Grid、Masonry 强制分配。离屏段收到定位请求必须让父目录把该段加入本轮工作集，先按段内索引测目标，再结合段前缀、VirtualPadding 和实际视口对齐；不能依赖下一次用户滚动才能唤醒。

一次显式定位只有一个所有者。新定位、用户打断、取消、目标段移除、宿主卸载要结束旧请求，取消的未完成请求返回 false，不允许在新段上重放。已有业务序号、选区插删顺序及当前列表的越界钳制行为需先由 P0 用例固定。

## 5. 工作量与迁移面

估算口径：**新增或实质重写后的手写 Dart 物理行**，含注释及空行，同一职责只计一次；不是净增行数。纯删除、机械改参数名、移动、Markdown 和生成页不计。具体任务以第 6 节为准，不通过删测试、压行或隐匿兼容层凑预算。

| 阶段 | 生产代码 | 测试／计数 | 主要不确定性 |
|---|---:|---:|---|
| P0 固定行为基线 | 0 | 150–240 | 已有测试覆盖与访问计数的可观测性 |
| P1 段目录与逆查询 | 110–170 | 160–240 | 零长度、浮点边界、负向坐标 |
| P2 统一 List 插槽和约束 | 140–220 | 130–210 | 重绘隔离、嵌套 VirtualPadding、自然尺寸 |
| P3 活跃窗口调度 | 180–280 | 170–260 | 离窗清理、脏段唤醒、零缓存和远跳 |
| P4 锚点、坐标、语义与移除 multi | 200–310 | 240–360 | 跨段变高、反向中心、无障碍与选区 |
| **P1–P4 混排算法小计** | **630–980** | **700–1,070** | 复用现有段内引擎，不是重写所有 RenderBox |
| P5 单构造、State 与监听 | 300–480 | 220–340 | 生命周期、帧尾校正和旧宿主共用 |
| P6 调用方、文档和出口 | 400–700 | 420–720 | 编辑器、菜单、品牌条带和大量测试夹具 |
| P7 完整验收与清理 | 0–40 | 110–200 | 性能负控、遗漏调用与资源回归 |
| **整次实施合计（不重复计小计）** | **1,330–2,200** | **1,600–2,570** | 不含 P0 后另行提出的需求 |

对 `44e56e4b` 已跟踪 Dart 文件做精确字符串初筛：`Scroll(` 143 处、`Scroll.single(` 114 处、`Scroll.virtual(` 102 处，合计 359 处、197 文件；`ScrollDriver` 342 处／140 文件，`VirtualListController` 15 处／13 文件。**这是文字命中，包含声明和文档工具字符串，不是 359 个业务调用或 342 个必须删除的控制器。** 前缀导入、点简写、转发参数和公开导出需另做符号复核。

```powershell
git grep -h -o -E '\bScroll(\.single|\.virtual)?\(|\b(ScrollDriver|VirtualListController)\b' 44e56e4b -- '*.dart' | Group-Object
git grep -n -E '\bScroll(\.single|\.virtual)?\(|\b(ScrollDriver|VirtualListController|MultiScrollViewport)\b' -- '*.dart'
```

P0 在实际工作树重扫，并记录对基线的增量。P6 同时查 `.md`、文档生成工具、测试支持代码及未跟踪的新调用，不可用整体替换污染 TwoAxisScroll、PageView 或自定义同名属性。

## 6. 串行实施清单（不得跳过）

路径基准：`src` 表示 [packages/core_widgets/lib/src](../../../packages/core_widgets/lib/src/)，`scroll` 表示其下 [cores/scroll](../../../packages/core_widgets/lib/src/cores/scroll/)，`T` 表示 [packages/core_widgets/test/src/cores/scroll](../../../packages/core_widgets/test/src/cores/scroll/)。下文新增文件是拟定落点，不代表已存在。

### P0 — 锁定基线和失败样本

- [x] 核对当时的用户决策、入口类型、控制器边界、两个仓库的版本和本仓工作树。读取本计划及后续勘误。核准 `VirtualListController` 的保留建议，未核准不启动破坏性迁移。记录 SDK、平台、测试配置、当前失败和并行会话修改，不改 el。
- [x] 对第 5 节的引用按“单正文／普通 List／混排／跨轴和分页／仅文档／测试夹具”列台账。记录每处 initialPixels、keepOffset、PageStorage、observer、外部 addListener、共享绑定、空正文和卸载处理。找出依赖具体视口类型的断言。
- [x] 固定第 7 节输入、可见几何及计数器。旧 `Scroll(children:)` 与旧 `Scroll.virtual` 分别基线；必须能区分“扫描 10,001 个候选后只画 15 个”和“只遍历相交候选”。负控若检不出旧全扫，修计数器再继续，不以负控预期失败污染常规测试。
- **出口**：基线可重放、旧例通过或已有失败明确隔离、负控成立，形成台账。此阶段不改公开 API。

### P1 — 只实现可测试的段目录

- [x] 新增 `scroll/virtual/internal/segment_index.dart` 及 `T/virtual/internal/segment_index_test.dart`。实现线性初始化、单点尺寸更新、总长、前缀、区间反查、等距优化和重复起点处理。只处理几何，不接触 Widget、BuildContext、controller 或业务 builder。
- [x] 固定种子构造朴素线性参考，逐次核对查询、改高、插删重建、空段、连续零高、超大高度和小数间距。实际访问计数证明单次反查不做前缀嵌套二分。
- **出口**：参考模型和边界用例通过，现有 `T/virtual/internal/extent_index_test.dart` 不退化。未完成前不动视口。

### P2 — 建立单一 List 内容树

- [x] 在 `scroll/virtual/viewport.dart`、`scroll/viewport.dart` 和 `scroll/box/base.dart` 接入插槽、方向性 padding、spacing、center、刷新末槽和结构版本。将普通项测量、交叉轴和 dry layout 逻辑从 `box/multi.dart` 迁入新路径，不复制第二份长期维护。
- [x] 在 `virtual/internal/layout.dart`、`render.dart`、`items.dart` 补足必要的段计数、局部几何、离窗、失效和目标唤醒协议。转交 VirtualPadding 内外留白，不把包装层算成新的业务行。纯 Widget 视口不参与目录。
- [x] 暂由现有 `Scroll.virtual` 作为内部验证入口，旧 public 构造尚未切换，不发布试验参数。验证普通盒、列表、网格、瀑布流、刷新切换、有键重排和空列表。不能用测试特例识别假段。
- **出口**：基本几何与语义、普通项重绘隔离和真实混排通过；无新增滚动宿主，无兼容分派开关。

### P3 — 消除逐帧全量扫描

- [x] 替换 `_onScroll`、`_layoutSegments`、`_paintBody`、`hitTestChildren` 和 `_visitBody` 对全链的常规遍历。维护上一缓存窗、本次缓存窗、脏段及命令目标。布局以本段最近一次局部位置判定 `canPan`，绘制、命中使用最新 pixels；非布局平移不使用上次可见集合冒充当前集合。
- [x] `render.dart` 明确区分未入窗估算、首次入窗、在窗滑动和退出。保持 builder 请求保活、recycler 换绑／停放、separated 语义及 `_advance` 重叠复用。多次远跳后离窗段不能累积活跃行。保活释放和非可见目标定位即使不滚动也必须生效。
- [x] 运行 `T/virtual/window_test.dart`、`T/virtual/internal/layout_regression_test.dart`、`T/virtual/list_lifecycle_regression_test.dart` 和对应 builder/recycler、网格、瀑布流子集。先验缓存内平移，再验跨越缓存、换向、零缓存和跳过大量中间段。
- **出口**：第 7 节 V2–V5 访问量达标。只减少 paint 而仍扫描全链不算通过。

### P4 — 几何闭环与淘汰第三个视口

- [x] 完成第 3 节锚点、反向、中心前段、刷新、宽度换代、显露和同帧收敛。检查 `position.dart` 的静默修正与 `applyDimensions`，`pinToEnd` 与编辑器／表单的 `adjust` 各执行一次，不覆盖用户新命令。
- [x] 打通跨段业务语义前缀、点击、真实坐标、拖选、停放隔离及双轴平移。前面虚拟段行数变化时必须更新后面业务索引；不能重建无关行。
- [x] 此时将旧 `Scroll(children:)` 也接入唯一复杂视口，删除 `scroll/box/multi.dart`、对应 part 和旧根类引用。保留 `T/box/multi_test.dart` 行为场景，替换绑定旧实现类型的定位方式；重绘与读屏用实际边界和业务序号验证，不删行为断言。
- **出口**：V1–V7 通过，旧三个构造暂时仍可编译但根视口已只剩两个。纯普通列表与混排互换时同一个 RenderObject 和 keyed 后代保持身份。此时才能开始公开 API 切换。

### P5 — 接管宿主与公开状态

- [x] 将 `internal/host.dart` 的共用逻辑提取给 `ScrollState` 和现有专用宿主，落实第 4 节的 Scope、只读监听、方法、命令取消和资源归属。先在当前可编译调用树上验证新 State，不能先删构造让整个包无法运行测试。
- [x] 新增 `T/state_test.dart`：GlobalKey 与后代读到同一对象、最近层、无祖先、无依赖、只监听单个值、切换内容、位置恢复、键盘与刷新、命令中断、重挂与卸载。核对滚动条和刷新器的 context 位于本层 Scope 内。
- [x] 冻结单构造目标签名、示例编译夹具和旧 API 负例，记录即将移除项。与 P6 在同一集成变更内完成；过渡期仅供内部验证，不能提交可对外使用的双套接口。
- **出口**：新增状态路径用例和 V8 通过，旧调用仍能运行；无第二份滚动状态、命令或监听链。下一步必须一次切换，不能发布半迁移版本。

### P6 — 一次切换及仓库迁移

- [x] 将 `scroll/scroll.dart` 切成 `required Object child` 单构造，移除旧命名构造、旧字段和单轴 controller。`scroll/index.dart`、`cores.dart` 及品牌包 show 链正确公开 ScrollState、ScrollDimensions 和需要命名的类型。同步迁移依赖方后才运行整包检查。
- [x] 机械部分：`Scroll.single(child: w) → Scroll(child: w)`；`Scroll(children: xs) → Scroll(child: xs)`；`Scroll.virtual(segments: xs) → Scroll(child: xs)`，一个段也不解包。手工检查 null、空列表、方向、宽高、Key、controller 及从参数类型推断的点简写。
- [x] 按下表逐组核对真实使用方。对旧 driver 的订阅区分：后代读取、上级命令、独立观察、其他组件拥有的轴。不能将同一个 GlobalKey 挂给多个 Scroll；原先的广播命令按存活 State 分别发出。旧位置监听必须解绑，不能每次 build 新建 Key。
- [x] 对旧构造和 `Scroll(controller: …)` 做解析后的反例检查，临时反例不入常规源码。运行 `docs` 下的 `dart run tool/previews.dart --write`，审查实际差异后 `dart run tool/previews.dart --check`。历史计划、迁移前示例和旧基线可明确标为历史，不算残留。被删文件的链接改用基线提交和路径说明，不留失效相对链接。
- **出口**：V9 通过；活跃生产、测试、示例、生成工具及新用法中旧单轴调用为 0，专用控制 API 未误删。P5–P6 合并作为一次 breaking change 验收。

| 消费面 | 必查对象和做法 |
|---|---|
| 核心交互 | `forms/picker/column.dart`、`forms/select`、`cores/menu`、`touch_action.dart`、`floating_toolbar`：原位置改为 State，非后代协作用稳定 Key 取目标；保留预选项、长按滑选、边缘自动滚动及关闭后重开。 |
| 编辑器与输入 | `cores/editable/state.dart` 的折行单轴分支仍需和非折行双轴共用编辑器持有的轴。通过内部共用宿主和同一 VirtualViewport 接入，不给 Scroll 偷加私有 controller 参数；保留 `VirtualPadding.listen`、行定位、内外滚动条、IME、光标、双轴切换和输入框对外绑定。 |
| 公共能力 | `widgets/page_view.dart`、`internal/two_axis_scroll.dart`、Table、Tree、Selection、Form、Scaffold、Tabs、Drawer、MenuBar：保留分页吸附、共享投影、双轴锁定、按轴找祖先、跨层显露和观察边界。 |
| 品牌 | `material2_ui` 的日期／时间、日历、弹窗；`win_ui` 的 ScrollStrip、ScrollFrame、导航、搜索、ListBox、RadioButtons、Taskbar、向导和弹窗。只转发单轴控制的壳同步改为 State 定位，滚动条装饰仍使用真实位置。 |
| 交付面 | 根 `example`、两个品牌 example、`packages/benchmarks`、`docs/lib`、`docs/test`、`docs/tool/previews.dart`、`docs/docs/scroll`、内核 README、相关导出和各包测试。更新操作示例及 API 引用，不篡改历史跑分数据。 |

### P7 — 复核和交付

- [x] 完成本节之后的全矩阵，汇总基线/新值、失败及重测、版本、真实命令、行数和遗留项。复核所有导入、类型和公共 API 注释。新增公共类型写中文文档，关键私有算法说明不变量；代码、测试、示例、文档可推断时使用 Dart 点简写。
- [x] 清理本次创建的临时内容并确认无所属测试残留；只暂存本任务路径，检查 `git diff --check` 和暂存差异，按仓库历史自动提交。功能提交示例：`refactor(core_widgets)!: 统一 Scroll 入口和混排视口，由 ScrollState 提供滚动交互`。
- **出口**：P0–P7 与 V1–V10 均有实证，无未授权偏离。不得把“尚未跑”“等待用户决策”或“受其他会话阻塞”登记为通过。

## 7. 验收矩阵和停止规则

下表是最低门槛。P1–P4 用现有构造驱动同一目标视口；P6 后改用唯一新入口逐项重放，不要求在 API 切换前编译未来签名。

| ID | 场景 | 必须观察到的结果 |
|---|---|---|
| V1 | 单正文、空列表、1 项、零高项、横纵向、无界纯普通项、RTL 和 reverse | 单正文 spacing 从 0 改成 100 几何不变；两普通项 20、40，间隔 6、两端各 5，收缩尺寸 76；有界填满，空内容不保留旧范围。不插入占位 Widget，不制造额外语义索引。 |
| V2 | 复刻 el 的 `test/cores/scroll/virtual_test.dart:1868`：高 600，头 100，中间 200 行 × 40，尾 80，外间距 20、段内 0、缓存 0 | 总长 8,220，max=7,620，第一行 y=120；尾项初始已挂载，跳到末端时 y=520。再验两个列表夹一个普通盒、空虚拟段、VirtualPadding 与混合网格。 |
| V3 | 高 600，普通项高 40，缓存和间距为 0，在普通区整行边界平移 32 帧。对照 100、1,000、10,000 个普通项，末尾分别有／无一虚拟列表 | 单次绘制窗口 15 项，候选访问 ≤17（两侧各允许一次边界检查；树下降次数另计）。纯平移的业务 build、child.layout、挂卸增量均为 0。命中、语义也不扫全链；关闭语义或裁掉最终绘制不能替代候选计数。 |
| V4 | 多段跨窗、快速换向、普通区直接远跳至末段，再跳回；缓存 0、250、视口倍数；builder/recycler/网格/瀑布流 | 缓存完整覆盖时业务新增构建和测量为 0；换窗只增量处理相交与退出／脏／目标段。固定段远跳不读中间业务类型，重复远跳后无旧窗口泄漏。复用 [已有十亿行及混排换向测试](../../../packages/core_widgets/test/src/cores/scroll/virtual/window_test.dart#L106)。 |
| V5 | 头部 100 + VirtualPadding 顶部 50 + 每行 40，`jumpToIndex(20)`；两个列表交替下命令、插删、取消，目标段原本不在缓存内 | 无外间距且范围充足时 offset=950。只作用于指定段；索引定位、同帧插删、Key 移动和离窗保活不串状态。取消、卸载必须结束 Future，不在新段重放。 |
| V6 | 变高、缩短、上方插入、尾部增长、宽度换代、正反向 center 与 anchor、拉伸和刷新 | 无空白、重叠、双重补偿或闪回；除合法范围夹断和显式定位外，稳定阅读锚误差 ≤1 物理像素。第 3.3 节的 132 和中心前增量 0 两例必须成立。贴尾与不贴尾分测。 |
| V7 | 键控重排、普通 ↔ 混排、读屏开关、预取、分隔符、拖选、IME、离屏显露、点击间隙 | 业务 State 不无故丢失；同一个 List 视口，绘制/命中/选择几何一致。读屏索引跨段连续，首个可见序号忽略预取，间隔与停放项不可点；原 [普通项](../../../packages/core_widgets/test/src/cores/scroll/box/multi_test.dart)、[语义](../../../packages/core_widgets/test/src/cores/scroll/semantics_test.dart) 和 [虚拟选区](../../../packages/core_widgets/test/src/cores/selection/docs/virtual_test.dart) 行为保留。 |
| V8 | GlobalKey、最近层和缺省层、滚动观察、活动切换、子树重挂、位置恢复、刷新、命令打断 | 非订阅读取不导致重建。拖动接惯性只出现一次开始和一次终止。尺寸未变零通知；布局校正后最终值一致，无通知重入，无遗留 tick、监听、请求或旧位置回调。 |
| V9 | 新旧 API 编译正反例、包公开入口、真实消费者和 docs 预览 | 只有单构造；所有 List 形态的根 RenderObject 类型与身份符合合同。按约定拒绝错误类型，提示单独虚拟段须放在 List；旧单轴签名不能编译。单轴改动不破坏两轴、分页、折行编辑、品牌和表单。 |
| V10 | 与 P0 完全相同的负载、候选计数和全包回归 | V1–V9 全绿，普通平移和虚拟缓存内平移无新增全量工作；计数、基准、静态分析和测试结果分栏记录。没有 profile 实测不能声称帧耗时已通过；不得用 debug pump 耗时代替设备数据。 |

### 执行纪律

1. **每步先说明将改／删什么，再操作。** 检查工作树，精确改动，禁止整文件覆盖并行改动；旧仓库仅作参照。完成每阶段写入下方台账：日期、基线与结果提交或待提交 diff、实际文件、命令、耗时、结果、失败轨迹、重测及下一步。审核通过才勾选。
2. **先小后大。** 先在 `packages/core_widgets` 逐文件执行 `flutter test --no-pub --concurrency=1 test/src/cores/scroll/…_test.dart`；单个子集外层限时 **10 秒**，不是只限制单个 test 的 timeout。超时即不合格，先定位并优化／拆分独立场景，不靠放宽时间或反复试跑通过。
3. **进程与临时文件。** 启动记录 PID、开始时间、命令行和父子关系；结束前重新核验归属，仅清理本次已确认的超时测试及子进程，复查并报告 `flutter_tester` 残留。临时文件和并行编译冲突的隔离副本统一放 `D:\.temp\<id>\`，结束核实绝对路径和归属后删除自己的目录，不加 `-Force`。
4. **最终全量。** 先完成 scroll、selection、editable、page_view、touch_action、表格／树／表单、两品牌和文档示例子集，再对工作区根和各成员执行 `dart analyze`，在实际有 `test/` 的 8 个成员（`docs`、`example`、`packages/core_widgets`、`packages/benchmarks`、`packages/material2_ui` 及其 `example`、`packages/win_ui` 及其 `example`）跑无头全量回归，记录实际通过、失败、跳过。先复查当日 workspace 变化。长耗时基准与前台设备采样单独列出并经授权，不在普通子集中启动；没有授权记未测，不伪报性能结论。
5. **必须停下的情况。** 用户决策变化、基线漂移影响设计、需要第三类视口或全局扁平挂载、需要更改控制权／公开签名、不能达成关键正确性或性能门槛、估算超上限需增加职责时，停在当前关口。记录原因、最小复现、选项及影响，先征得用户同意并更新本计划，再继续。一般实现缺陷在本阶段修复重测，不降低标准、不跳步、不暗加回退入口。

### 执行台账

2026-12-29 勘误（用户核准）：docs 自 f5194476 起撤出旧 API 生成链，P6 改用现有 previews.dart --write / --check 和示例源码验收，不恢复已删除的工具。详见[调用点和复测记录](BASELINE.md)。

| 阶段 | 状态 | 证据／阻塞 |
|---|---|---|
| 设计 | 已完成源码评估 | 见第 2、5 节；未改运行时代码，未做新实现跑分 |
| P0 | 已验收（2026-12-29，本次功能提交） | 用户核准保留行控制器；详见 BASELINE。core_widgets 下 flutter test --no-pub --concurrency=1（下同）：multi_test 11/11 5.67s、list_lifecycle_regression 3/3 5.84s。work_test 按规模拆分（误用 -n 已改 --name）：100 含 V5 8.62s、1000 5.67s、万项混排/普通 6.14/6.55s。viewport、multi、virtual/viewport 断言探针：32 帧普通候选 15，混排 101/1001/10001，实画 15，业务 build/layout/挂卸 +0。定高增删旧值 800/800 而非 920/840，已隔离，P3 修。下一步 P1。 |
| P1 | 已验收（2026-12-29，本次功能提交） | virtual/internal/segment_index.dart 与同名测试：400 轮固定种子对照，单点更新、重建、等距、1e12、零高、直接树下降。segment_index_test 3/3 6.69s，extent_index_test 4/4 5.19s。下一步 P2。 |
| P2 | 已验收（2026-12-29，本次功能提交） | virtual/viewport、internal/{items,layout,render}、viewport 增加薄槽与协议。parameters 10/10 9.28s、window --plain-name 混排色块 4/4 6.12s、segments 3/3 5.73s、semantics 33/33 7.38s；新 V2 在内部视口注入间距。下一步 P3。 |
| P3 | 已验收（2026-12-29，本次功能提交） | virtual/viewport 与 internal/render、position：窗口游标、脏段与退出集、取消和插删修复。work 100/1000 4.72s、万项混排 5.67s（滚动/画/命中/语义候选 16/17/16/16，实画 15，业务增量 0）；组合首轮超时清理无残留，按场景拆分并直接启动 SDK flutter_tools.snapshot test --no-pub --concurrency=1 --no-version-check（下同），V4/V5 4.20/5.38s。window 10、layout_regression 8、list_lifecycle 3、grid_recycler 23、masonry_stability 6、list_recycler 13 通过（5.34–6.73s）。邻近自然段估值导致 3100≠1300，补近邻首测后 list 10/10 6s、segments 7/7 5.16s，下一步 P4。 |
| P4 | 已验收（2026-12-29，本次功能提交） | 删除 box/multi.dart，整合 scroll、viewport、position、virtual/{viewport,internal/{render,layout}}、box/base。修正旧 IndexedSemantics 定位、Offset 同名遮蔽和测试语义父节点读取后，geometry 6/6 4.49s（132、逆向中心、贴尾、身份、跨段读屏），work 万项 2/2 6.14s（纯/混候选 16/17），segments 7/7 4.70s、multi 11/11 4.56s、parameters 10/10 5.51s、single 14/14 5.91s、refresh 15/15 6.01s、双轴 13/13 4.53s、semantics 33/33 6.39s、selection/docs/virtual 17/17 6.84s。下一步 P5。 |
| P5 | 已验收（2026-12-29，本次功能提交） | internal/host、position、scroll、index、state；冻结 const Scroll({super.key, required Object child, …})，去除 single/virtual/children/segments/controller，保留 initialPixels、keepOffset 与配置。parameters 10/10 4.67s（断言无第二宿主）、scroll 24/24 5.27s、双轴 13/13 4.56s、page_view 51/51 5.91s；state 首轮刷新等待未推进动画，超时清理无残留，修正模拟帧后 6/6 4.31s。P6 使用同一测试夹具和隔离旧签名反例，一次集成。 |
| P6 | 已验收（2026-12-29，本次功能提交） | 以 ea29fc94 的最新文档为准，239 个已跟踪文件及新增夹具见本次 diff。临时反例 5 种均拒绝（7 条预期诊断），正例通过，旧单轴调用为 0。previews --write 无差异，--check 163。State 9、segments 7、scroll 24、single 14、smooth 8、选区 6、折行/工具条 6、分页 51、touch 7、表/树 2/1、picker 7、form 6、M2 drawer 5、Win frame 5、docs 性能 3 均通过（4.09–6.75s）。修正 docs 工作目录及无匹配的 form 筛选；docs scroll 冷启动超时清理无残留，按场景拆分 4+3 通过，5.86/5.30s。下一步 P7 无头全量，长基准已授权。 |
| P7 | 已执行（2026-12-29，本次功能提交） | V1–V9 通过，V10 工作量通过，静态分析 9/9，常规回归 5,293 通过、2 项无关失败；无头长基准 47/47。复核 90 组进程记录，所属测试进程及 flutter_tester 残留均为 0，专属临时目录已删除。见下文。 |

### P7：重放与实测（2026-12-29）

运行环境同 [P0 迁移台账](BASELINE.md)，集成复核基线 `2e7cdf51`。P0 之后并行提交的示例分组和 ComponentProvider 合并照常保留。改动文件以本次功能提交为准。按 Git 物理行口径（含注释、格式和机械迁移）：

| 范围 | 文件数 | 加行 | 删行 | 净变化 |
|---|---:|---:|---:|---:|
| 核心 scroll 目录 Dart | 13 | 926 | 555 | +371 |
| 所有非测试 Dart（含上行、示例） | 133 | 1,576 | 1,212 | +364 |
| 测试 Dart（含基准） | 108 | 2,474 | 1,682 | +792 |

核心 scroll 从 **44 个文件 / 7,947 行**变为 **45 个文件 / 8,318 行**。删除 `box/multi.dart`，新增 `state.dart` 与 `virtual/internal/segment_index.dart`，没有另建第三个根视口。统计口径与第 5 节排除机械迁移的估算有别。

#### 工作量和正确性

- V1–V2：`state_test`、`box/multi_test`、`virtual/segments_test` 验证 Widget 忽略 spacing、普通项收缩为 76、混排窗口高 600 时首行 y=120、总长 8,220、上限 7,620、尾项 y=520。
- V3–V4：`virtual/work_test` 的普通区高 600、每行 40、零缓存、连续整行平移 32 帧，逐帧断言实际绘制 15，业务 build / layout / mount / dispose 各增 0。两个方向的边界检查计入候选。虚拟缓存内平移业务增量也为 0；`virtual/segments_test` 和 `virtual/window_test` 覆盖三档缓存、跳过中间段、十亿行、混合网格/瀑布流快速换向。
- V5–V7：行定位穿过头部和 VirtualPadding 后为 950；固定行插删锚点从旧值 800 → 800 → 800 修正为 800 → 920 → 840。跨段定位、取消、移除、同帧 132、中心前增量 0、贴尾、Key 身份、语义、选区、IME 均由核心包回归覆盖。
- V8–V9：`state_test` 验证 GlobalKey、最近层非订阅读取、帧尾尺寸与位移、换轴中断、恢复、显露、刷新与非法参数。P6 的编译反例和预览命令见台账。P7 初跑核心包 3,758 通过、2 失败（159.97 s）：本层滚动条平台选择、卸载后测试夹具仍强取 State。修正后子集 27/27、2/2，耗时 5.34、4.59 s。Windows 嵌套滚动条测试先误计固定轨道，分开检查框和正文后 6/6，5.22 s。
- V10 工作量对照如下。普通列表与混排现在使用同一 List 视口；额外一次边界检查不等于多画一项。

| 普通项数 | P0 纯普通 / 混排绘制候选 | 最终纯普通 / 混排绘制候选 | 最终实画 | 最终滚动 / 命中 / 语义候选 |
|---:|---:|---:|---:|---:|
| 100 | 15 / 101 | 16 / 16 | 15 | 16 / 17 / 16 |
| 1,000 | 15 / 1,001 | 16 / 16 | 15 | 16 / 17 / 16 |
| 10,000 | 15 / 10,001 | 16 / 16 | 15 | 16 / 17 / 16 |

#### 静态分析与无头全量

在根目录及 8 个成员分别执行 `dart analyze --format machine`，最终均为 0 诊断。测试从成员目录调用 SDK 的 `flutter_tools.snapshot --no-version-check test --no-pub --concurrency=4 -r expanded`，各包串行，长基准单列且并发为 1。下表不累计重跑次数，耗时含工具启动。

| 常规成员 | 通过 | 失败 | 跳过 | 秒 |
|---|---:|---:|---:|---:|
| packages/core_widgets | 3,760 | 0 | 0 | 155.98 |
| docs | 62 | 1 | 0 | 15.80 |
| example | 91 | 0 | 0 | 27.59 |
| packages/material2_ui | 480 | 0 | 0 | 60.69 |
| packages/material2_ui/example | 128 | 0 | 0 | 36.88 |
| packages/win_ui | 354 | 1 | 0 | 46.86 |
| packages/win_ui/example | 418 | 0 | 0 | 110.20 |
| **合计** | **5,293** | **2** | **0** | |

两项失败不在滚动路径：`docs/test/widget_boundary_test.dart` 的 IDE 字族约束、`packages/win_ui/test/example_imports_test.dart` 的 WinLabels 目录缺项。核对 `45a45a92` 时已有同样的声明及目录差集，未改字体、目录或放宽测试。滚动回归通过；全仓不能登记为全绿。

#### 经授权的无头长基准

`packages/benchmarks`：**47 通过、0 失败、0 跳过，30.45 s**。复用 `test/src/cores/docs_performance_test.dart` 挂载 docs 实际示例并点击 Run。每侧预热 12 帧、采样 96 帧、结束位置 1,296。页面从派发位移到帧末停表，再对比段的直接渲染子项。以下为本轮无头 Flutter 测试的毫秒读数，不是设备 profile、栅格耗时或 FPS。

| 场景 | 实现 | Min | Avg | P95 | Max | 峰值帧 | 该帧新增 / 移除 | 同帧既增又减的帧数 |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| List | ListView | 0.380 | 0.665 | 1.070 | 2.370 | 13 | 0 / 1 | 0 |
| List | VirtualList | 0.213 | 0.641 | 2.362 | 3.720 | 16 | 1 / 1 | 21 |
| Grid | GridView | 0.343 | 0.948 | 2.738 | 5.272 | 39 | 0 / 0 | 0 |
| Grid | VirtualGrid | 0.198 | 0.637 | 2.001 | 2.748 | 44 | 2 / 2 | 21 |

List 在部分帧仅平移，在换窗帧集中处理增删。本次最小值与均值较低，而 P95 和峰值较高；这与换窗工作集中相符，单次测量不能证明全部慢帧的原因。Grid 本次峰值反而更低。同负载 1,000 项 builder 的正反向计数两侧一致，List 各构建/布局 22 项，Grid 各 44 项。Div 同一预览的 100 行首次挂载（Flutter / Div，ms）：SizedBox 8.696 / 6.024、ColoredBox 7.584 / 5.107、Text 21.380 / 20.949、Button 40.149 / 19.399。没有启动前台或真机。

#### 收尾评估：能否移除 VirtualListController？

**可以取消业务方持有的控制器，保留内部按段执行命令的能力。** 本次按已核准的 P0 边界保留现有类，以下仅为后续建议，没有发布第二套入口。

1. 现在的 `VirtualListController` 仅引用一段 `RenderVirtualItems`。行定位、插删和取消实际由该段处理；位置、运动和请求互斥已经属于宿主。仓库内除测试和导出外，调用方是 docs 跳转/增删两个示例及编辑器行定位。
2. 后续可把行定位、插删通知收进 `ScrollState`。仅有一个可定位列表时自动选它，混排中有多个列表时按稳定的段 Key 指定，未指定且有歧义时明确报错；不能因头部或网格变化而让同一行号定位到别的列表。复用目录，在结构变更时维护目标，透传 VirtualPadding，不为每帧滚动增加扫描。
3. 停止与新请求复用宿主的取消通道，段卸载或换绑必须结束原 Future。折行编辑器与双轴编辑器都复用内部行定位协议，不强制依赖单轴 ScrollState。下一轮切换时重跑 V5、编辑器定位、docs 跳转/增删和 V3 工作量对照。
