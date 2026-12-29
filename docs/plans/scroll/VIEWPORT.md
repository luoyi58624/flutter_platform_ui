# Scroll 三构造与自定义视口：交接实施计划

**状态：供实现会话先审核、再实施。** 源码基线 `8dedb57e`，2026-12-30。独立原型已经删除，以下不是仓库已实现的功能或现成补丁。不要从更早的工作树恢复代码。

## 交接边界与先后顺序

1. 用户指定的是 **`Scroll.viewport(viewportBuilder: (context, state) => Widget)`**。`viewport` 是命名构造，不是参数。RenderObject 通过同一份 ScrollState 读位置、参与布局，不能要求返回指定基类或把两个 position 作为回调参数。
2. 三个构造是一种交互模型的三种布局入口。`Scroll` 负责配置，`ScrollState` 统一拥有输入、位置、运动、交互状态、恢复及发布时序；RenderObject 按约束测量、开窗并投影。内部可保留单轴算法与通用边界，不能有第二套控制器或业务专用分支。
3. **先给用户审核意见**：对照本文逐项确认可行性、实际签名、原型不覆盖的风险、将改/删哪些文件和测试。没有冲突再按 V0–V7 实施；若必须改变用户定下的回调、增加公开类型、放弃某种交互或改变其他组件的契约，先说明并取得确认。每阶段开始前汇报范围，结束时报告证据与下一步。不要让先建临时接口再讨论变成既成事实。
4. 与 [API_REVIEW.md](API_REVIEW.md) 的关系：原来先修 R1–R8，保留这些用例及后续 [FINISH.md](FINISH.md) 恢复的 **随内容滚动的 padding**。不能改回 builder 固定裁剪。旧计划 P1–P5 中的删除 adjust、改监听公开面、删除 Observer 切 SDK 通知、刷新公开 API 改名和缓存下沉等，按用户当时“另行确认”的范围分开列，未获进一步确认不要一并做。为共享三种布局可以调整内部实现，不为此破坏现有外部调用。
5. [TABLE.md](TABLE.md) 的“不得为表格在 Scroll 加专用后门”仍有效；其中“正文必须是默认 children”由本轮明确的通用命名构造取代。Table 仍在自己的包里，宁可先保留现有接入，也不能在 Scroll 内判断 Table。旧 [PLAN.md](PLAN.md)、[AXES.md](AXES.md) 是历次快照，不把已删除的接口当现行要求。
6. 理想顺序：V0 核基线 → V1 三构造与分派 → V2 尺寸回传 → V3 通用边界 → V4 单项 → V5 Table → V6 交叉回归 → V7 文档和验收。先补测试；V1–V3 允许作为一个可编译批次，不发布暂不可用的构造。不要改无关示例、锁文件或其他会话的工作。

路径简写：`C = packages/core_widgets/lib/src`、`S = C/cores/scroll`、`B = C/base_widgets/data/table`、`T = packages/core_widgets/test/src/cores/scroll`。以下行号是基线定位提示，以符号为准。

## V0｜先保存对照和已知失败条件

- [ ] 记录 HEAD、git status、暂存区、SDK 与测试环境。核对 [构造](../../../packages/core_widgets/lib/src/cores/scroll/scroll.dart)、[State](../../../packages/core_widgets/lib/src/cores/scroll/state.dart)、[默认视口](../../../packages/core_widgets/lib/src/cores/scroll/virtual/viewport.dart)、[Table 入口](../../../packages/core_widgets/lib/src/base_widgets/data/table/view.dart) 和 [布局](../../../packages/core_widgets/lib/src/base_widgets/data/table/viewport.dart)。并行代码变动先与作者核对；按文件局部修改。
- [ ] 记录当前 `Scroll` 的 const、`children` 类型、Builder 包装顺序、滚动位置与触发源。检索现有 `Scroll(...).children`、`find.byType(VirtualViewport)`、`ScrollViewport`、`Scroll.of`、`_viewKey` 的调用和测试。特别保护 M2 Dialog 对默认 children 的使用，及 `T/state_test.dart` 的默认视口身份。
- [ ] 先在原版运行 Table 三个测试文件、`T/state_test.dart`、`T/padding_test.dart` 与下文 R1–R8 分组。记录原有错误，不能复用旧提交的通过总数。性能对照只比相同约束、平台、物理、数据、预热与采样规则。
- [ ] 保存下面实验的可验证行为，不复制探针中的临时实现。新测试只用公开 API 写自定义 RenderBox；内部对象身份的检查另放白盒用例。

**独立原型边界**：隔离副本里，真实 Table 的 `table_test.dart` 14 项及 `table_identity_test.dart` 3 项原样通过。`scroll_binding_test.dart:51` 原断言 `state.widget.children.isNotEmpty` 失败；另一个只将该断言改为 viewportBuilder 非空的副本通过后续手势断言，**不是原套件全绿**。原型还复现未提交尺寸时不能滚动、切换后旧尺寸残留、缺少刷新挂载时请求数为 0。原型未证明生产级语义、全部选区、无障碍、刷新、重挂或性能均达标。

## V1｜三个入口，只保留一套宿主

### 用户看见的调用

```dart
Scroll(
  padding: const .all(16),
  spacing: 12,
  children: [
    header,
    VirtualList.builder(itemCount: count, itemBuilder: buildRow),
  ],
)

Scroll.single(
  overflowX: true,
  child: document,
)

Scroll.viewport(
  overflowX: true,
  viewportBuilder: (context, state) => TableBody(
    state: state,
    model: model,
  ),
  builder: (context, viewport) => TableFrame(body: viewport),
)
```

以上是三个独立调用片段，TableBody/TableFrame 是业务示意，不是在公共滚动包新增的类型。

| 入口 | 必填与专属配置 | 布局 |
| --- | --- | --- |
| `const Scroll(...)` | `required List<Widget> children`，现有 padding、spacing、paintOrder；旧缓存接口未另行迁移前仍归本构造 | 永远走混排视口。空、单项、单懒段、多段之间不能按数量切换类型 |
| `const Scroll.single(...)` | `required Widget child`，支持随内容滚动的 padding；不收 children、spacing、paintOrder 或段缓存 | 一个普通盒子，不能只是 `children: [child]` 的别名。single 表示子项数，不是单轴 |
| `const Scroll.viewport(...)` | `required Widget Function(BuildContext context, ScrollState state) viewportBuilder`；不要求传 child/children，不收 viewport 对象。内部留白、间距、行列、缓存由自定义布局负责 | 回调返回普通 Widget 树，可以是带子树的 RenderObjectWidget。自定义布局自行投影 XY，外层不再平移 |

- [ ] 保留共用的 key、builder、scrollAxis、reverse、overflowX/Y、initialPixels、keepOffset、pinToEnd、physics、scrollBehavior、scrollbar、onRefresh/refresher、越界效果、clip、主滚动区、键盘、命中、语义和恢复等行为。不要把旧版特有的 adjust 强加给两个新构造；共享参数默认值与断言一致。最终列一张签名差异表。
- [ ] 继续是同一个 `Scroll extends StatefulWidget` 和同一个 `ScrollState`。可用 const 命名构造存互斥字段，内部静态预设构建函数在 build 时取配置；不要在 const 初始化列表构造捕获参数的闭包、改成 Object child 或引入公开模式枚举。既有默认 children 保持非空列表类型；其他构造即使内部有缺省值，也不得靠空列表判断类型、创建占位混排视口。
- [ ] 在 `ScrollState._buildViewport` 替换唯一写死的 `VirtualViewport(...)` 创建点。先完成轴 bind、输入配置，再在本层 State 之下调用 viewportBuilder。`identical(Scroll.of(context), state)` 必须为 true。`builder(context, viewport)` 只装饰已创建的真实窗口，两者可并用。viewportBuilder 可以因父重建再次执行，常规滚动不应每帧调用它。
- [ ] `_viewKey` 既用于默认行查找，又被 `_save` 用作挂载检查。确保三构造都有正确挂载判断，默认 key 仍能直达实际混排根。只有默认构造解析 `VirtualViewport.findList`；single/custom 的 `hasList` 和 `jumpToIndex` 返回 false，增删通知不影响内层 Scroll。不要遍历任意子树冒领列表。
- [ ] 默认构造的空→普通→混排→单虚拟段→空，保留同一个 RenderObject 与 State。明确切换构造时，同 key 允许沿用 State，但必须断开旧窗口、取消失效的行命令、ticker 与手势；使旧尺寸失效，偏移作为候选按新范围裁剪。普通闭包重建不算换宿主。自定义根移除/更换时也要处理未报尺寸的空窗。

## V2｜让 RenderObject 只通过 State 读位置、交回尺寸

### 缺口与建议签名

[ScrollHostPosition.acceptsInput / applyDimensions](../../../packages/core_widgets/lib/src/cores/scroll/position.dart) 和 `ScrollState.jumpTo/scrollTo` 都受已测量状态限制。现有范围由 `_RenderVirtualViewport._layoutSegments` 直接提交。自定义盒子的 size 只代表窗口，不能据此猜内容总尺寸。**仅仅把默认视口替换成回调返回值不够。**

原型验证过的最小候选方法如下。实现者须先复核签名及生命周期；这是审核建议，不是让外部取得内部位置对象的授权。

```dart
/// 在实际布局中提交本次窗口和逻辑内容；false 表示需要重读偏移后重选窗口。
bool applyDimensions({
  required Size viewportSize,
  required Size contentSize,
  Offset correction = .zero,
});
```

- [ ] 输入：布局读取 `state.offset2D`、`offset`、`axisDirectionOf` 等实时 getter。`offset2DListenable.value` 在静默校正期间可能还停在上一帧，只作变更信号，不能作为本轮布局依据。业务不用导入 src、ScrollInternals、ScrollHostPosition 或滚动专属渲染基类。
- [ ] 每个逻辑窗口只有一个尺寸提交者。viewportSize 是实际正文窗口，遵守父约束；contentSize 是参与滚动的完整逻辑内容，允许小于窗口。双方约定内容 padding、冻结区和刷新 gap 各只算一次。校正为实际测量相对本轮起点的增量，不是目标坐标。检查有限、非负的 Size 和有限的增量；负增量合法。零高/零宽合法，不能在 dry layout、固有尺寸、paint 或普通按钮点击时写入。
- [ ] State 按物理 X/Y 映射到已启用的内部轴，max 按 `max(0, content−viewport)` 计算；只在主轴加尚未计入的刷新 gap。保留 reverse、RTL、pinToEnd、允许的回弹与恢复优先级。主副轴都执行，禁止短路导致一轴没提交。未启用的轴不能因上报巨大宽度自动创建。
- [ ] 先保存本轮布局使用的 XY，再应用一次校正和新边界，比较**最终 XY 与本轮输入**。不要只返回主轴结果，也不要把两条位置的返回值直接相与：correctBy 可能早已改变坐标。false 时立即重读 getter；窗口依赖位置的布局在同一帧重新计算行列。单项若仅按实时位置绘制，无须因偏移重测整块正文。限制循环并提供非收敛诊断；已消费的 correction 不得下一轮重复施加。
- [ ] 提交中不 setState、不通知祖先、不打断正常惯性、不发布测量中间值。每轴最终更新按现有时序去重；显式行跳转仍需通知一次并保存，纯布局修正不制造输入事件。旧状态/旧窗口/延迟回调不得回写新宿主。不要新增独立的公开 correctBy、位置对象或第二个控制器。
- [ ] 自定义渲染示例需写出 attach/detach、updateRenderObject 换绑、销毁和同一 State 改轴时的配置更新。不能仅比较 State 身份就跳过更新。指针移动时只重绘，还是需要重新布局，由渲染层按窗口变化决定。必须使 paint、hitTest、applyPaintTransform 和语义共用同一坐标变换。
- [ ] 明确未上报的处理：首帧无几何不能滚动，不能继续使用其他窗口的旧 max；开发模式给出可定位诊断。不要为强制每帧上报使静态子树无意义地重新布局，也不能拿回调函数 identity 作为尺寸生命周期。

## V3｜保持公共滚动边界，但不强制自定义视口继承

关键位置：[公共渲染](../../../packages/core_widgets/lib/src/cores/scroll/viewport.dart)、[盒视口](../../../packages/core_widgets/lib/src/cores/scroll/box/base.dart)、[刷新挂载](../../../packages/core_widgets/lib/src/cores/scroll/refresh/internal.dart)、[选区沿祖先找视口](../../../packages/core_widgets/lib/src/cores/selection/core/auto_scroll.dart)。

- [ ] 名字和私有类数量由实现者决定，优先复用现有 `_ScrollViewportMixin`、`_RenderBoxViewport`、`ScrollAxisPort`。默认视口已经有主轴能力，不能重复包两次。single/custom 可由内部提供不平移正文的主轴边界；仅启用副轴时再补副轴能力。**不是**要求 viewportBuilder 返回 ScrollViewportWidget、继承 RenderScrollViewport、接收 position 或实现专用接口。
- [ ] 路径由外向内：Div 输入 → 默认滚动条/越界装饰 → 外部 builder 的固定区域 → 贴住真实窗口的两轴能力与裁剪/刷新 → 具体内容。保持弹窗、编辑器、表格可自己放置轨道。两轴顺序以现有行为为准；外框 padding 不得参与真实显露距离。主体只被具体布局平移一次。让位式刷新只有一处计算 gap 与起点，避免内容被再推一次。
- [ ] `Scroll.reveal`、`state.ensureVisible`、焦点 showOnScreen、平滑滚轮悬停截断、选择/拖放边缘滚动和命中沿渲染树找内部 ScrollViewport。保留同一位置身份、稳定的 offset relay、contentViewportRect、允许的设备、选区更新和默认裁剪。自定义视口不装入混排列表，不让刷新指示器或内部端口成为业务子项。
- [ ] 区分“保留通用能力”和“猜出自定义几何”：固定列遮挡、未挂载虚拟项定位、文档虚拟选区映射不是任意盒子的通用能力。Table 自行判断冻结带与真正能显露的中间区域，固定列不能被 ensureVisible 错误横移。选区可见性与命中不能看见被裁去的内容。不能为补救这些情况对外开放内部位置类型。
- [ ] 三构造启用 onRefresh 时都要实际挂载指示器和边缘协作方。不能只初始化 `_refresh` 却漏掉 RenderObject.attach；反例是按钮执行但业务请求数为 0。运行态由同一 State 协调，不在每次 rebuild 新建请求，切换布局和移接时先解绑再重绑。仅调整内部持有关系，不顺手删除另行待确认的旧方法。验证 Android 悬浮、iOS 占位、未达阈值取消、触发一次、关闭、迟到完成、换配置和卸载。
- [ ] 每个逻辑视口只算一层，语义报告轴向、范围和支持的操作，刷新不占业务序号。若今后切换 Flutter 官方通知，仍只计一层深度；此次先保护现有上层观察行为。
- [ ] 对照：300×500 窗口，目标左上为 (440,740)、大小 20×20，默认最短显露应到 (160,260)，且实际 hitTestable。左右固定留白再测 R6。不能仅断言 state.offset 正确。

## V4｜single 实现与验收

- [ ] 一个普通内容盒；无 SegmentIndex、_SegmentSlot、虚拟窗口和逐项来源。禁止为了复用默认路径塞一项 children。检查老版本 `2755a041^:packages/core_widgets/lib/src/cores/scroll/box/single.dart` 仅作算法参考：旧版假设单轴，公共父类已经变化，不能直接恢复。
- [ ] 按阅读方向解析 padding，先缩小内容预算，解除主轴上限。明确轴保留正常交叉轴约束；放开交叉轴或自由拖动时内容须自定有限尺寸。先量正文，加回内容 padding，再按原父约束得到窗口。首尾留白进入行程，不缩小裁剪和滚动条。短正文松约束自然收缩，紧交叉约束按既有契约撑满；dry layout 和固有尺寸只读。
- [ ] 统一计算位移：正向按起边留白减像素，反向按窗口长度减正文长度减终边物理留白再加像素。覆盖水平 RTL、主轴 reverse 和 X/Y 溢出组合。仅偏移变化不重测正文；更新绘制、命中与语义。既有刷新间隙、裁剪、阴影和可访问性不退步。
- [ ] `T/box/single_test.dart` 中当前部分用例实际测的是 `Scroll(children: [w])` 并查找 VirtualViewport。保留默认路径必要回归，平行增加真正 single 测试。传入要求 VirtualConstraints 的懒段应有可读报错，指向默认构造，不自动退化全量。
- [ ] 300×500、正文 600×1000、四周 padding 10、overflowX=true，max=(320,520)；scrollTo(70,140) 后子项相对位移 (-70,-140)，布局计数不变。横向 reverse，视口宽 300、正文 900，首帧 x=-600，jumpTo(50) 后 x=-550。再测自由拖动、热换 child、松约束、空盒及 RTL。

## V5｜Table 首个真实自定义视口

### 主体与固定区

- [ ] [B/view.dart](../../../packages/core_widgets/lib/src/base_widgets/data/table/view.dart) 使用 `Scroll.viewport(overflowX: true, viewportBuilder: (context, state) => _TableRows(scroll: state, …), builder: …)`。不设 `scrollAxis: null`。保留 LTR 物理坐标与表格自己的 RTL 镜像。只传入一个 State，不再给构造传伪造的 children。
- [ ] 保留 `builder` 中的 _TableFrame、表头、分组、固定数据行、合计，以及通过本层 State 只包正文的双向轨道。顶部/底部先测量，给正文真实剩余窗口。320×240 且头、固定行、合计各 40，窗口高 120；正文 19 行×40，maxY=640。空表仍按列总宽横滚；没有列走原空态。
- [ ] [B/viewport.dart](../../../packages/core_widgets/lib/src/base_widgets/data/table/viewport.dart) 复用 _LazyHost/_LazyElement、行高索引、_TableGrid 和 _TableLine；不改成 LeafRenderObjectWidget 或强塞 VirtualList。将回调提供的 State 一直传给 _RenderTableRows，替换时解绑旧状态并重绑。窗口高以真实约束为准，核对 grid.limit 的每个用途；无界高度仍按原契约自然布局，不能造无限 Size。
- [ ] 正文 size 是父级允许的实际窗口，另报 `(max(列总宽, 正文宽), 行高索引总长)`；空数据也报新范围。行高实测变化、保留编辑焦点的最短显露在**本轮**折算成最终 correction，只提交一次有效增量。若焦点和锚点同时发生，按同一基准计算，不能重复累加。修正后重选行窗和列窗；表头、固定行、正文、合计同帧读同一 X。保留编辑器跨固定区的业务行身份。
- [ ] 从 `(+grid.pan, rowTop)` 改为 `(0, rowTop−state.offset)`，不再抵消不存在的外层平移；中间列仍 `prefix−pan`，两侧不动。统一 slotOffset 给 paint/hit/applyPaintTransform/语义。无行窗变化也必须重绘：旧实现 `_scrolled` 只在换行 markNeedsLayout，因为以前有外层代平移；新实现滑 3px 必须真实移动 3px。保证滚动不重绘无关祖先。
- [ ] 表格的 `TableController.scrollTo(rowKey)` 继续从业务 Key 查行高前缀后使用 State，不向内核注入页码、列、行或筛选策略。定高行只挂固定列与可见中列；自动行高要测整行，不能宣传自动行高也有完全列虚拟化。

### 用现有测试压住回归

- [ ] 运行 [table_test.dart](../../../packages/core_widgets/test/src/base_widgets/data/table/table_test.dart) 全文件：千列分组、横移 49950 后只新增中列 499/500/501、纵移 40000 后标题与单元格仍对齐；固定带、轨道、悬停、空态、过滤+缩列同帧夹断和按行键远跳。
- [ ] 运行 [table_identity_test.dart](../../../packages/core_widgets/test/src/base_widgets/data/table_identity_test.dart)：焦点、输入法组字、排序、固定/取消固定、展开、编辑行跨千行重排和卸载。
- [ ] [scroll_binding_test.dart](../../../packages/core_widgets/test/src/base_widgets/data/table/scroll_binding_test.dart) 的旧结构断言要求 children 非空。先记录原断言与新设计冲突，再改成针对性**正向**断言：回调非空，真实自定义正文已布局且绑定同一个 State，正文路径没有默认段视口。保留原有排序、纵拖、横滚、行高拖动、范围与命中坐标，不能删交互断言。
- [ ] 独立测试双轴同帧收缩后冻结带与正文的真实绘制、命中、语义，不用下一帧 pumpAndSettle 掩盖首帧错误。确认仍能从表头滚轮滚动正文，不重复消费。

## V6｜必须通过的跨构造矩阵

| 场景 | 预期 |
| --- | --- |
| 默认路径 | 普通项高 60 + 2000 行、行高 40，跳到 500 后为 20060；混排行定位、段身份和已有缓存/列宽策略保持 |
| 自定义回调 | 仅用公开入口的普通 RenderBox 报 800×1800，实际窗 300×500，max=(500,1300)；普通滚动不重复执行 viewportBuilder，业务 Widget 不按帧重建 |
| 锁轴 | 主轴纵向允许 X，先定位 (40,90)，拖 (-40,-80) 得 (40,170)；自由模式归零后同一拖动得 (40,80)。再测横排、RTL、嵌套和轨道 |
| 两轴夹断 | 同一 State，(420,1100) 时内容缩至 350×650，首帧 (50,150)。检查实际挂载窗口与坐标；不能只等帧尾监听 |
| 不提交尺寸 | 初次返回静态 SizedBox 不等于滚动内容；旧窗口 max=500、offset=90 后切成不报尺寸的新窗口，不能继承旧行程。测试旧动画、旧 Future 和监听释放 |
| 身份和生命周期 | 三种构造两两切换、不同 Key、单窗口内部替换、builder 增减固定装饰、GlobalKey 移接、切轴、禁用副轴、空内容与卸载。旧回调不得复活。未换窗口时监听身份稳定 |
| 完整交互 | 每个入口测滑块、滚轮、键盘、触摸、回弹、嵌套、下拉刷新、ensureVisible/reveal、选区自动滚动、焦点、语义和恢复；交叉场景特别测单项与自定义 |
| 历史防退化 | 对照 [R1–R8](API_REVIEW.md) 跑 `T/index_regression_test.dart`、`axis_window_test.dart`、`padding_test.dart` 及 `test/src/widgets/page_view_test.dart`。保留首页留白命中、编辑器、树、M2 Dialog 和 WinUI 轨道测试 |
| 扩展复核 | 基线另测离窗最宽行后追加窄行、系统恢复时交换主轴、内容收缩后重挂、立即 XY 通知、动画刚转吸附时变宽、接力跳过禁止该设备的祖先。区分旧问题与本次回归，不把待确认的 API 迁移混入 |

## V7｜交付清单

- [ ] 阶段输出：改动/删除文件、原因、最终签名、测试命令与耗时、通过/失败/未测、遗留风险。新增 Dart 公共成员及重要内部方法有文档注释；能推断且语义不变处使用点简写，限制顶级函数。
- [ ] 更新 `S/README.md`、`docs/docs/scroll`、`docs/lib/examples/scroll`，提供三个最短示例、正确的自定义 RenderObject 换绑/同帧提交样例和适用边界。无需批量替换所有 `Scroll(children: [w])`。检查品牌入口、README、迁移说明及预览。docs 目录以 `dart run tool/previews.dart --check` 验证，确需更新才 --write 后复检。
- [ ] 限定文件子集，如在 packages/core_widgets 运行 `flutter test --no-pub --concurrency=1 test/src/cores/scroll/state_test.dart`。每批子集最多 10 秒，记录 PID/启动时间/命令行；超时核实进程树与专属路径，只清自己的进程并复查 flutter_tester。临时产物放 `D:\.temp\<任务id>`，结束清干净。并行冲突用隔离副本，不放宽测试，不改他人无关内容。
- [ ] 子集后跑静态分析及受影响工程常规全量。单列性能：相同正文、窗口和平台下比较默认单项与 single 的创建、布局、重绘，以及真实 Table 同窗微移、跨窗、内存；无头工作量不冒充设备帧耗时。需要额外资源的长基准遵循用户授权。新失败或功能缺口不得宣称验收通过。
- [ ] 核对 `git diff --check`、导出与提交路径。使用中文 Conventional Commits，仅提交本任务变更。向用户报告最终 commit、复测入口、哪些旧计划项另行待确认。不要把临时探针、编译缓存或无关锁文件提交。
