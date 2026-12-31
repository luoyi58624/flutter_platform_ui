# Scroll 重构：实际改动、遗漏的依赖与后续执行计划

**状态：暂停在 A7，未提交。下面的 R0–R9 是补充提案，不是已经批准的实现。**
最初实施前写的 A0–A7 原文保留在文末，不能用这份事后补充替代当时应有的说明。
实现起点为 `da25d96b`。盘点时 HEAD 为 `c7fa89f0`，中间是并行的 Material 2 文档提交，不属于本任务。
本文路径以仓库根为准；以下简写 C = `packages/core_widgets/lib/src`，S = `C/cores/scroll`，T = `packages/core_widgets/test/src`。

## 1. 先回答：到底要驱动什么

滚动只改变视口相对于内容的偏移。每个启用方向需要像素、上下界、视口尺寸、速度和当前动作。
用户拖动、滚轮、滚动条、程序命令都写同一个位置。内容决定范围，手势只决定本次输入改哪些分量。
**这些都不要求用户传入驱动对象。** 旧库的几个类型不能混为一谈：

| 名称 | 当前做什么 | 是否必须独立存在 |
| --- | --- | --- |
| `ScrollState` | 处理命令，提供非订阅读取、可监听值、刷新和定位 | 是，用户明确指定的唯一滚动交互入口 |
| `ScrollHostPosition` | 一维位置和运动，布局提交范围，处理边界、速度、动画中断、嵌套余量 | 内部需要这些算法；不等于还要一个外部控制器。命名与是否公开另议 |
| `ScrollDriver` | 保存可挂载多个位置的集合，转发 jump/animate/stop、挂载回调和通知 | 它不是物理算法。去掉它涉及现有调用方的公开契约，不能只删构造参数 |
| `PageDriver` | 继承上一行，把页码换成像素；还被日历、翻页器调用 | 需要页码语义，不要求 Scroll 知道页码 |
| `VirtualListController` | 旧实现只保存单个 RenderVirtualItems 的引用，转发行命令 | 本轮已移除；State 按本层列表身份定位，需继续回归 |
| `ScrollBindings` | 本轮新增的参数包。既不驱动物理也不保存偏移 | 不是用户需求。混入四种组件的细节，建议删除；目前仍在工作区 |

### 1.1 未事先讲明的参数，逐项追溯

`S/internal/host.dart` 定义 `ScrollBindings`，`S/scroll.dart` 的构造参数和字段均能看见它。
即使不通过包入口导出这个类型，命名参数仍出现在 Scroll 的声明里。标为 internal 不是解决方案。

| 字段 | 谁写入 | 谁读取、何时读 | 如果直接删除，具体破坏什么 |
| --- | --- | --- | --- |
| driver | PageView、Editable、Tree、Table | 位置创建与重绑、PageStorage 保存 | 旧对象可能一直未挂载，命令失效；表格的私有字段例外 |
| secondary | Editable 不换行、Tree、Table | 交叉轴创建与重绑 | 旧的横向监听者断开，不代表横向平移本身失效 |
| page | PageView | 初值、宽度改变、恢复与保存 | 若直接保存像素，换页宽后页码会错 |
| onPosition | PageView | 构建视口时设置吸附函数和隐式滚动，订阅页变更 | 滑动可能停在半页，焦点翻页和回调失效 |
| contentWidth | TreeWidths.contentWidth、编辑器最长行加内边距 | 行布局前后；行测量可能在同帧改变最大宽度 | 只看当前可见盒宽可能漏掉已测最长行，行切换时产生横跳 |
| widthListenable | 树宽度缓存、编辑器内容宽度 | 视口 attach、update、detach 期间订阅 | 最宽行缩短、删除后无法及时收回横向行程 |
| crossDirection | 树的 RTL | 计算横向起点和滚轮符号 | 从错误的一边露出深层标签；这不是 reverseX 的需求 |
| tableViewport | Table | `ScrollState._buildViewport` 替换普通视口，传入两条轨道 | 不能简单改成普通大盒：会丢失冻结区域和二维稀疏窗口 |

### 1.2 本轮实际改过什么

- [已改] `Scroll` 从 Object child 改为必填的 children，新增 scrollAxis、overflowX、overflowY、builder。保留原有主轴 reverse，不增加 reverseX、reverseY。
- [已改] 移除 Scroll 的 padding、center、anchor、shrinkWrap、viewportDecorator。单个普通内容也由分段视口布局。旧的独立 ScrollHost Widget 不再构造。
- [已删] `S/box/single.dart`、`S/internal/two_axis_scroll.dart`、`S/virtual/internal/controller.dart` 三个文件。没有删除表格、编辑器、树或分页业务。
- [已改] `S/state.dart` 新增 offset2D、offset2DListenable、dimensionsOf、scrollTo、scrollBy、按轴 stop、hasList、jumpToIndex、notifyItemsInserted/Removed。原 offset、jumpTo、animateTo 仍表示主轴。
- [已改] 表格构造目前传 `children: const []` 再通过 tableViewport 替换视口。这个实现绕开了统一内容入口，不能作为最终方案。
- [已改] 为了让特殊组件继续连接旧位置，加入了上述配置包。原计划只写“内部适配”，没有披露构造参数、空列表绕行、控制器存续和维护成本。这是计划偏差。
- [已改] 初版位置层反向依赖组件预设；已将生命周期移入 scroll.dart 所属库，并移除表格跨层私有导入。依赖测试单独重跑已通过。
- [已改] 原 `Scroll.padding` 的部分多项用法换成了固定的 builder 留白。这对可见区域、边缘滚轮和滚动条命中并不等价，需逐一复核，不得视为机械迁移完成。
- [已改] 工作区内使用旧构造的示例、测试、两套 UI 库、基准和说明已做首轮迁移。具体文件见后面的改动清单。
- [未改] 没有给 Scroll 增加公开 controller；没有删除 PageDriver、ScrollDriver、TreeController、Editable 的历史外部接口。没有替用户决定是否破坏这些接口。
- [未完成] 第一次全量运行并非同一份最终源码；当前没有全绿结论。尚未执行本轮长基准，不沿用上一轮帧耗时作为本轮结果。

### 1.3 审批与停止规则

1. **现在只做盘点。** 在决定下一步前不改实现、不改测试、不提交半成品。保留所有并行修改，不执行工作区回退。
2. 每批开始前先说明要动哪些类、删除或新增哪些 API、谁会受影响、将跑什么。每批结束说明实际结果，不等到最后汇总。
3. 新增命名参数、配置类型、控制器、Widget、改变公开构造或把特殊组件详情塞入 Scroll 时必须暂停，先展示原因、替代方案和调用示例。不能只在计划中写“适配”。
4. 每个阶段先核实当前差异，不能把早于最后一次相关修改的通过结果当作验收。已在运行的全量只作为问题清单。
5. 不把某项测试变绿作为改变行为的理由。旧测试若依赖已确定移除的行为，写明哪条契约被替代、新断言验证什么；其余断言保持。
6. 需要由我先验证再说明的范围：是否允许破坏专用组件历史接口；表格是否允许改造现有冻结布局。这两件事应先由实现者给出真实调用方、兼容承诺与可验证的方案，不把实现细节推回给使用者。

## 2. R0：冻结目标、审查变更，先于下一处源码修改

### 2.1 入口、约束与动作

以下是希望留下的业务写法，不是再定义一份构造。其他物理、刷新、缓存、键盘和无障碍参数继续保持原义。

```dart
Scroll(
  key: scrollKey,
  overflowX: true,
  builder: (context, viewport) =>
      Padding(padding: const .all(12), child: viewport),
  spacing: 8,
  children: [
    header,
    VirtualList.builder(key: rowsKey, itemCount: count, itemBuilder: buildRow),
    footer,
  ],
)
```

- 默认垂直：解除普通项高度上限；宽度继承父约束。只有 overflowX 为 true 才放开宽度。设置 overflowY 不改变这一规则。
- 横向：宽度不限，高度继承父约束，overflowY 为 true 才放开高度。主轴 reverse 和 RTL 只影响阅读顺序。
- null：两个方向都接受正文拖动，按纵向排列子项。面板应给出有限内容尺寸，不能依赖无限轴上的填满。表格、编辑器和树不走这一路。
- 300×500 紧约束，内容 300×1000，行程 (0, 500)。开启横向溢出、内容 500×1000，行程 (200, 500)，手指在正文斜拖仍只改变 y。
- 父级只限制最大 300×500，内容 120×80，普通视口允许收缩到 120×80。父级若要求最小宽 300，最终宽度不能为 120。
- 固定留白 10 后，300×500 的有效窗口变成 280×480。800 宽的普通项和四列网格混排时，普通项横向行程 520，网格每列 70，不能按 800 排列。
- 单个普通项没有间距。多项只在相邻参与排版的项之间加间距。空虚拟段、零高普通盒、VirtualPadding 自身留白沿用直接段语义。
- 普通项主轴无限时按内容取尺寸。虚拟 builder / recycler 缺失有限主轴预算时，在调用 itemBuilder 之前报错，不自动退化为全量。
- 触摸正文只注册一种拖动。明确轴、不明确轴的事件互斥。滚轮、滚动条与键盘按实际行程工作，不以正文拖动方向作为额外锁。
- State 拥有可用行程和动作的唯一写入口。布局时静默校正；帧尾发布最终读数，不在 layout 回调同步触发用户重建。
- 先验证旧主轴 API 和已有反向行为；本轮不额外删除 reverse，不把去掉 Scroll.center 误做成删除 VirtualList.center。

### 2.2 需要真实保留的能力与不应偷带的实现

| 能力 | 归属 | 禁止做法 |
| --- | --- | --- |
| 位置、惯性、边缘、动画、指针序列 | ScrollState 与每轴既有算法 | 另造控制器、另造偏移缓存作为第二份真值 |
| 可见段查找与区段锚点 | 视口和现有段目录 | 每次滚动从首项扫描，或对所有行运行 builder |
| 业务行号与插删 | State 选中本层目标段，再交原行算法 | 全局注册表；默认操作多个列表中的第一个 |
| 树宽度、编辑器行宽 | 各自内容的布局与缓存 | Scroll 上新增业务宽度字段；逢滚动测量所有离屏行 |
| 页码、吸附、页宽恢复 | PageView | 将页码含义写入普通列表的状态恢复 |
| 表头、合计、固定列、正文列窗口 | Table | 用嵌套横纵滚动替代；把表格构建函数存到 Scroll 配置 |

**R0 放行标准：** 先确定当前遗留的专用接口是否必须保持兼容；没有批准时不新建转发壳，不批量删除公共接口。记录确认的取舍后再开始 R1。

## 3. R1：先收敛普通视口，再动专用组件

前置：确认 R0。目的：把已经出现的问题与后面的接口变动分开，避免同时定位布局和控制错误。

### R1.1 输入和可见尺寸

1. 逐项对照 `S/internal/input.dart`：垂直只装 onVerticalDrag，横向只装 onHorizontalDrag，null 只装 onDrag。核对 onDragDown 不能只因副轴存在就推迟短内容按压。
2. 记录每个接受方向的动作代号、指针来源、速度和取消原因。第二指接管不二次触发同一轴；像素命令只使被接管轴的旧代号失效。
3. 重跑 `T/cores/scroll/axes_test.dart`、`two_axis_binding_test.dart`。分别检查明确垂直时横向分量为零、自由平移时两个分量都生效、松手后惯性独立。
4. `S/internal/host.dart` 当前把 hitTestBehavior 传入外层事件节点。实测固定 Padding 的左侧 8 像素和右侧滑块轨道。不能让 .opaque 修复留白后破坏 .translucent 或 .deferToChild 的穿透。
5. 重跑 `parameters_test.dart` 的三种命中，`T/cores/div/event/div_test.dart` 的父子竞争和 `tap_test.dart` 的短内容按压。禁止把失败改成仅断言不抛异常。
6. 约束明确的固定尺寸测试使用紧约束；业务层需要撑满可用宽度时由对应子项指定。不能为迁就零宽的测试夹具让所有弹窗强制铺满。
7. 对刚调整的 drawer、smooth_scroll、wheel_handoff 夹具，与修改前的触点和尺寸对照。保证实际命中原目标、消费量和转交时刻没变。

### R1.2 内容测量与性能

1. `S/virtual/viewport.dart`：普通项用父级交叉轴约束，溢出时解除上限；先累积主轴跨度、更新最大交叉尺寸，再 constrain。首轮用父级上限估算虚拟窗口，最终尺寸不同时在本轮纠偏。
2. 检查父约束松紧切换、普通子项改宽改高、最大项被移除、列表异步变短。交叉轴最大值缩小时最多重扫一次本层槽位；仅平移时不重扫所有常驻项。
3. `S/virtual/internal/layout.dart` 与 `rows.dart`：列表溢出按已测行扩宽；Grid 轨道、Masonry 列宽始终使用有限预算。确认宽度不是拿父级原始宽度越过 builder 的内边距计算。
4. `S/virtual/internal/render.dart`：验证 _measuredCross 何时清零。纯滚动、等价 rebuild 不应丢失已测最长行；数据替换、删除最宽行、字体变化须能收回行程。若现有单峰值无法区分这些情形，先报告需要的缓存与复杂度，不直接建每行全量表。
5. 验证 `VirtualPadding` 传递可用宽度、局部偏移、缓存预算和 precedingScrollExtent；普通 Padding 仅用于常驻内容。覆盖嵌套留白与首行定位组合。
6. 单盒查询干布局、四个固有尺寸、反向起点和阴影裁剪。覆盖空 → 单盒 → 混排 → 单段 → 空，不更换视口 RenderObject，不丢业务 Key。
7. `S/box/base.dart` 目前只剩一条布局路径。核对已删除的单盒刷新尺寸缓存不会造成拖动重排；剪裁、命中、选区自动滚动与语义都使用同一原点。
8. 滚动量仅改变交叉分量时，虚拟窗口开销应为零；主轴越过缓存才允许新行构建。单独测反向与 RTL 入口。

**放行标准：** R1 的定向测试全部通过，示例边缘可接收滚轮且短内容可点，普通项平移工作量与第 10 节基线相同。否则只修同一行为，不进入专用组件改造。

## 4. R2：位置和行命令归 State，不再向 Scroll 传控制器

### R2.1 位置与交互

- 入口文件：`S/scroll.dart`、`S/state.dart`、`S/internal/host.dart`、`S/position.dart`、`S/internal/input.dart`。
- 一般用户通过 GlobalKey 或 Scroll.of 获取 State。Scroll.of 不注册 InheritedWidget 依赖；滚动通知不能使所有后代逐帧 rebuild。
- 主轴初始值为 initialPixels。主轴方法只写主轴，二维方法只写传入的坐标。未传的分量不能被默认为 0；零时长与立即移动一致；无效值不污染现有位置。
- State 读取 offset2D 的坐标顺序固定为物理 x、y，即便主轴是 horizontal 也不能对调。isScrolling 表示任一轴活动；若继续保留单轴 motion、dimensions，文档明确它们是主轴读数。
- 初次挂载只创建所需的位置。更换轴或关闭溢出前中断旧动作、解除监听；移接 GlobalKey 的旧视口仍需完成 detach，因此释放顺序必须有回归测试。
- 添加位置校正的监听测试：同一布局多次修正只在帧尾发布最终值；停止动画要完成 Future，不能让旧 tick 回写。
- 检查同时发起 x/y 命令时听到的中间值。需要原子通知时先约定同步语义，不用额外的计时器掩盖双通知。
- 主轴和副轴 PageStorage 只用一个键。验证单轴保存再切到溢出、横向为主轴、keepOffset 关闭、临时卸载再回来。当前 RestorationMixin 只有主轴 RestorableDouble，不能宣称双轴恢复已完全覆盖。

### R2.2 行号定位

- `S/virtual/internal/items.dart` 将列表自身 key 与业务行步长传入渲染对象；分隔构造每条业务记录对应两个物理槽位，末尾没有多余分隔符。
- `VirtualViewport.findList` 只在主动命令时检查本层直接段，允许穿过 VirtualPadding，不能进入普通子树、内嵌 Scroll、网格或瀑布流。命令复杂度取决于直接段数，不取决于十万业务行。
- 只有一个按需列表时省略 listKey。多段无 key、目标缺失、键冲突、未挂载、已卸载、空列表时不移动。多段测试需包含两个相同类型的离窗目标。
- jumpToIndex 先取消上一条定位，再在布局中测量目标；变高行须先确定目标锚点，再补测其前面的缓存项。分隔行测试曾出现 30 px 偏差，不允许通过增加容差消除。
- 业务行插入、删除后保持原有阅读锚点，锚点自身被删除时按原顺序找后继。位置命令、手势、stop 和卸载都要终止等待中的 Future。
- 复测 `T/cores/scroll/virtual/{geometry,segments,work,list_lifecycle_regression}_test.dart` 和 `T/cores/selection/docs/virtual_test.dart`，含 950 px 目标、800 → 920 → 840 锚点链和选区保持。

### R2.3 取消对 ScrollDriver 的底层依赖：先定兼容边界

当前 `ScrollHostPosition.internal` 构造就接收 driver，`bind` 可换绑。去掉外部字段但继续在 Scroll 内部 new 两个 ScrollDriver 不能称为“全部交给 State”。

1. 将位置创建所需初值、方向和物理直接从 State 提供。像素、运动、监听、销毁留在位置上；删除位置为 driver 的 attach/detach 而持有的反向依赖前，完成下列调用点迁移。
2. `S/scrollbar/scrollbar.dart`、`scrollbar/view.dart` 实际需要的是一个轴的位置、范围和动画通知，不需要位置集合。新内部路径直接消费本轴位置；自定义 Scrollbar.build 若改变签名需列出外部实现，不能静默破坏。
3. `C/cores/selection/core/auto_scroll.dart` 当前有 SelectionScrollTarget.controller 路径。改为订阅真实视口的 scrollOffsetListenable；在尚未挂载和换绑时重新取位置，不缓存已释放的引用。
4. 若批准保留旧专用接口，旧对象只在对应专用组件外层关联自身的 State，不给 Scroll 增加 driver、observer 形式的配置入口。原多挂载语义要保留或明确列为不兼容，不能悄悄改成“只控制最后一个”。
5. 若批准彻底去除公开像素控制器，则同步删除两个 UI 包转导、Input 参数转发、相关示例和测试依赖。不得以改名为 Link、Port、Handle 等方式重新创建同一个控制器。
6. 在 R3–R6 的最后一个消费者迁完前，分支上保留旧类型以便逐批编译。只在 R7 证实没有消费者后删除，不通过临时空实现保持编译。

**放行标准：** 决定兼容方式，给出每项对外变更和对应迁移写法；滚动条滑块、长按、键盘、滚轮与主动显露仍操作同一个位置。

## 5. R3：表格——两条私有驱动可删，冻结视口不能顺手删

**实际证据：** `C/base_widgets/data/table/view.dart` 的两个 ScrollDriver 字段仅用于创建、传入和 dispose。
`viewport.dart` 中同名的 _vertical、_horizontal 是 ScrollHostPosition，不是上述两个对象。它们在布局中提交正文高度、最大横移量，监听滚动，并对冻结表头、固定列和数据区做不同变换。

1. 先将表格测试从读取 `widget.bindings!.driver` 改为用户可观测的 State 几何、行列屏幕坐标与固定区域命中；保留 49950 横移、40000 纵移和单行编辑所需的工作量断言。
2. 删除表格私有的两条 ScrollDriver 字段及 dispose。既有的表格业务 Controller 继续管理排序、选择、列宽和行高，不承担像素运动。
3. 只使用默认纵向和 overflowX。横拖正文不改 x，横向滚轮与轨道可以移动；固定列与表头位置不漂移，拖动行高手柄不同时滚动正文。
4. 表格是本轮真正的结构例外：它不仅装饰视口，还自己计算每帧需要挂载的行和列。不能声称 builder 外包一层 Padding 就能替代这部分。
5. 推荐先做可撤销的单项验证：用现有 builder 布置表头、合计和轨道，用 children 中的虚拟正文承载数据行。复用已有每行横向列窗口和固定列投影。主视口只接收扣掉固定区的约束。
6. 具体核对 _RenderTableViewport 的行高索引、排序重排、bodyIndexOf、实测行高、预置行高、当前行 reveal、占位、固定行与编辑焦点。每个功能必须有唯一负责测量和移动的对象，不能内外各 applyDimensions 一次。
7. 先做既有固定行高场景，再做变高、冻结和拖动行高场景。若虚拟段无法复用表格自己的行高索引，停止并给出缺口和独立改造量，不直接把表格重写为全量 Column。
8. 若暂不批准表格结构改造，则只提交已核准的独立步骤；不把空 children、隐藏的替换回调或另一套表格入口作为“已统一”交付。
9. 验收文件：`T/base_widgets/data/table/scroll_binding_test.dart`、`table_test.dart`、表格其余专项、`docs/test/scroll_test.dart` 的 ID 500 示例。增加拖动固定列边界、横滚后编辑、数据缩短夹紧、滚动条只覆盖正文的检查。

**停止点：** 是否允许把现有表格的行布局改接普通虚拟段，是超出纯滚动接口清理的决定。必须在第 5 步之前明确，不先改后问。

## 6. R4：树——保留标签宽度缓存，去掉对 Scroll 注入宽度的需要

- 文件：`C/base_widgets/data/tree/{controller,tree,width}.dart`。TreeController 当前对外暴露 horizontalController / verticalController；TreeState 使用它们关闭预览、夹紧偏移、键盘显露和选择后跟随。
- `TreeWidths` 已有稀疏宽度页、峰值和标签起止信息。它处理的是树的缩进和可阅读区域，不是滚动动作。不可用当前行宽度直接代替，也不能为求最大宽度预建全树。
- 将树的 ScrollState 关联放在树自身，使用已有 State 的位置和监听；键盘显露先按 rowHeight 与行序号算最小纵移，再按实际标签前缀计算最小横移。
- 在树行的渲染层报告有限自然宽，或用既有缓存给行显式的有限内容宽。行宽改变请求本层内容布局；不通过 Scroll 构造传递回调。
- 保持同帧目标校正：此前 TreeWidths.contentWidth 在拿到实测标签后会消费 pending reveal。替代方案若只能下一帧露出标签，须先证明没有闪跳，不能仅验证动画结束的位置。
- RTL 从阅读起点计算偏移，明确测试缩进深于可用宽度的标签。不要用 reverseX 来掩盖树的阅读方向。
- 树控制器更换时先退订旧预览监听，取消旧 pending，再绑定新数据。目录闭合、最宽节点删除时缩小行程并纠偏，不保留无效空白。
- 对外可见的旧横纵字段是否移除按 R2.3 决定。列出 win_ui 的树导航、长数据基准和现有测试中的直接使用者，不只看内核编译结果。
- 验收：LTR / RTL、Home / End、展开后显露、程序定位、深层节点仅露出前缀、悬停关闭、上万行远跳、长标签变短。比较前后实际创建节点数。

## 7. R5：编辑器——把宽度、光标、选区与滚动拆开核验

这里不能把“把光标移进视口”误说成需要一个新控制器。位置命令只是最后一步，之前是业务几何计算。

| 现有调用 | 实际需求 | 迁移目标 |
| --- | --- | --- |
| `C/cores/editable/state.dart` 的 revealLine | 离窗逻辑行进入窗口再取 caret 的真实几何 | 已接入 State.jumpToIndex，保持异步取消和 mounted 检查 |
| 同文件的 _watchScroll、_onScroll | 移动时停止光标动画、更新几何 | 订阅实际位移，不借另一个控制器镜像偏移 |
| 同文件的 decorateViewport、外层滚动条 | 占位符、行号区、行内组件、轨道有各自的布局 | 用 builder 放装饰，不把固定区计入行程 |
| `rendering/semantics.dart` | 读可用方向、范围并执行辅助滚动 | 按当前可用轴查位置，不保留上次软换行前的对象 |
| `input/geometry.dart` | IME 输入矩形扣除确实出现的滚动条 | 保留实际轨道和文字方向判断，不能只看 overflowX |
| 选区 backend 和 auto_scroll | 横移时同步高亮、拖到边缘继续选中 | 绑定实际视口与稳定监听，不能丢失文档或跨层误滚 |
| `C/base_widgets/forms/input/editable.dart` | 单行把外部参数映射到水平，多行映射到垂直 | 审查既有外部 API，不把输入框的参数直接塞入 Scroll |

实施顺序：

1. 固定多行模式为垂直滚动，softWrap=false 才开放横向溢出；保持单行输入的横向编辑语义。明确测试软换行前后的输入、光标、选区、撤销和焦点是否保留。
2. 先记录最长行、内容左右留白、实际视口宽度的计算式，再在编辑器自己的行布局中表达有限内容宽度。不能将 `double.infinity` 传给要求有限宽度的文字排版。
3. 只在宽度确实改变时请求布局。最宽行离开缓存不缩回，删除或折行后重新求峰值。核对已有 contentWidth 的更新时机，杜绝子布局同步触发祖先 build。
4. 接入 State 的滚动与校正通知后，逐项替换 _watchScroll、选区重绘、IME 几何和读屏动作。动态关闭副轴时，先退订再释放，不对已 dispose 对象重新 addListener。
5. 对外若要去掉 scrollController，逐个列出 `material2_ui/lib/src/components/form/{input,input_number}.dart`、`win_ui/lib/src/controls/{input,rich_edit,text_editor}.dart` 的转发变化及调用者。未批准的删除不做。
6. 验收：编辑器横向滚轮期间隐藏工具条，停止后恢复选区；默认纵拖不改变 x；长行末尾点击、光标移动、触控板、候选框、横向滚动条、行号和折行模式切换全部验证。
7. 必查 `T/cores/editable/selection/toolbar_scroll_test.dart` 的 Android / iOS 两组结果。首轮旧用例依赖横拖正文；当前改成横向滚轮信号，须同时独立验证明确纵向时横拖不消费，不能只换测试输入。

## 8. R6：分页——页码换算留在 PageView

文件：`C/widgets/page_view.dart`、`C/widgets.dart`、`T/widgets/page_view_test.dart`、`docs/lib/examples/scroll/pages.dart`。
消费者还有 Material 2 日历、Win UI 的 flip_view 和 pager。它们要的是“去某页”，不应维护滚动位置的另一份副本。

1. 在 _PageState 内计算一页跨度 = 主轴可用长度 × viewportFraction。父约束变化前保存逻辑页值而不是直接保留像素。跨度为零时不做除法。
2. initialPage、keepPage、PageStorage 和恢复 ID 在分页组件中解释。普通 Scroll 只接收像素；分页保存时关闭重复的像素恢复，防止两个层次写入同一键。
3. 页码命令用本页 ScrollState 做换算，保留 page、jumpToPage、animateToPage、previousPage、nextPage 的行为。保留页级命令不意味着保留对通用像素驱动类的继承关系。
4. 现有 _snap、allowImplicitScrolling、onPageChanged 归 PageView。只在首次挂载或实际参数变化时设置吸附策略；取消、卸载或换页控制者时释放旧监听。不要把 onPosition 作为 Scroll 的新命名参数。
5. PageView.isCurrent 目前通过 position.driver 的类型识别页。删除该依赖前改由最近页面所属的实际视口验证身份，防止内层列表和后台表单抢当前页。
6. 一次迁移只处理分页，不同时替换日历的业务逻辑。验证整页、分数页、末页不足、页头尾留白、纵横切换、RTL、反向、拖动打断、窗口尺寸变化、恢复和无障碍翻页。
7. 已有 51 项分页测试是在进一步收敛前通过，完成本节必须重新运行，不引用旧结果代替。

## 9. R7：移除配置包的验收顺序

本节是拟议方案，不是已经完成的删除。每个阶段都要能解释剩下的引用，不以换名或换一个容器字段代替删除。

| 顺序 | 删除前必须证明 | 才能拿掉 |
| --- | --- | --- |
| 1 | 表格已不需要单独传入两个旧控制器，冻结区仍正确 | 表格私有 driver、secondary |
| 2 | 表格布局与正文只提交一次范围，固定区和列窗口的专项通过 | tableViewport 及仅为此分支存在的参数转发 |
| 3 | 树和编辑器都能从实际内容产生有限宽度并收回行程 | contentWidth、widthListenable、树的 crossDirection 注入 |
| 4 | 分页自己处理页宽、吸附与恢复，并能识别当前页 | page、onPosition |
| 5 | 所有使用者都已改接本层状态，旧公开依赖有明确处置 | 剩余 driver、secondary 依赖 |
| 6 | 旧字段引用为零，所有专项仍通过 | ScrollBindings 定义、Scroll.bindings 参数、字段及测试注入点 |

- 不允许为清零搜索结果把这八个字段变成一个 Record、InheritedWidget、全局映射、特殊 Key 或一组随意的 State setter。
- 不使用第三个滚动构造模式，不把表格、分页、编辑器的业务名留在 Scroll 构造或通用位置代码里。
- 检查 `S/index.dart`、core_widgets/cores.dart、material2_ui.dart、win_ui.dart 的公开导出，以及从消费者代码写 `.new(...)` 是否仍能把内部配置注入普通 Scroll。
- 对外接口的可见性以实际调用代码为准，不能只检查库有没有 export 类型名。

## 10. R8：回归、性能、文档——当前记录与下一轮标准

### 10.1 已跑过的结果（不是交付验收）

| 工程 | 首轮无头全量 | 当前判断 |
| --- | ---: | --- |
| packages/core_widgets | 3721 通过 / 45 失败 | 2 项导入、3 项抽屉、6 项 Div 手势、2 项编辑器工具条、4 项平滑滚轮、28 项滚轮交接。导入检查后来单测 18 项通过。其余有修改，未全量复验 |
| docs | 63 通过 / 1 失败 | 原有 IDE 示例字体边界失败，未改；scroll_test 单独 7 项通过 |
| example | 87 通过 / 4 失败 | 桌面三个平台的刷新轨道悬停、选区页面左侧滚轮。已改外层命中，尚未复验 |
| packages/material2_ui | 479 通过 / 1 失败 | 抽屉交接，已修改场景尺寸，待复验 |
| packages/material2_ui/example | 128 通过 | 需要在最终同一版本重跑 |
| packages/win_ui | 354 通过 / 1 失败 | 原有 WinLabels 入口检查失败，未改 |
| packages/win_ui/example | 418 通过 | 需要在最终同一版本重跑 |
| packages/benchmarks | 未跑本轮长测 | 已有运行授权；当前暂停，不以历史数字替代 |

- 七个常规成员合计 5250 通过、52 失败。其中 50 项必须按本轮问题处理，2 项在上轮已有记录。不同套件运行期间有局部修正，不从全量失败数中手工扣减。
- 根和 8 成员进行过静态分析，首轮出现表格括号提示；中间又有内部类型导出的问题，后一次根分析结果为空。最后一次命中修改后的完整 9 项还未重跑。
- `docs` 的 `dart run tool/previews.dart --write` 与 `--check` 已跑，检查 164 个预览。当前页数包含并行文档变更，不把那些变更归入滚动。
- 语义与刷新同批曾达到 10 秒上限，按进程身份终止后无遗留；拆为独立文件，语义 33 项、刷新 15 项通过。以后继续拆跑，不放宽 10 秒。
- S 目录按 Dart 源文件实际行数，起点 45 文件 / 8318 行，暂停时 42 文件 / 8132 行。净减 186 行只说明体量，不证明接口合理或帧更快。

### 10.2 定向验收顺序

| 批次 | 路径或场景 | 判据 |
| --- | --- | --- |
| U1 | test/imports_test.dart | Text 不依赖 Icon；base_widgets 不穿透 cores 私有文件 |
| U2 | scroll/box/single、multi、scroll/axes、parameters | 固有尺寸、紧松约束、非法窗口、二维与明确轴、动态切换 |
| U3 | scroll/internal/smooth_scroll、wheel_handoff | 真正移动内外层；首笔、500ms 锁、移出、换轴键、反向 |
| U4 | scroll/state、two_axis_binding、scroll、refresh、scrollbar | 复用 State，通知、拖动、按压、惯性、程序命令与刷新互斥 |
| U5 | scroll/virtual/geometry、segments、work、list_lifecycle_regression | 稳定阅读位置、分隔行、离窗和列表消歧、只访问窗口 |
| U6 | scroll/semantics、selection/docs/virtual、editable/selection/toolbar_scroll | 可见几何、选区、横向移动和重新显露 |
| U7 | base_widgets 下 table、tree、drawer 与 widgets/page_view | 冻结区、树深层、横滚信号、抽屉交接、页宽改变 |
| U8 | docs/test/scroll_test.dart、scroll_performance_test.dart | 真实点按钮，List 与 Grid 各自两侧依次滚动，重测不累加上一轮 |
| U9 | example/test/src/pages/{refresh,pages}_test.dart、Material 2 抽屉 | 原鼠标与滚轮坐标不动，边缘命中和面板交接通过 |
| U10 | 根和八成员分析，再跑所有常规工程 | 同一最终源码；失败按文件和用例记录，不能只报专项通过 |

每个子集单独计时；运行前记录 PID、启动时间、完整命令和父子链。超时只结束匹配本轮身份的进程，复查 flutter_tester，拆分后再跑。全量与已单独授权的长基准各自记录，不把完整工程伪装为单个子集。

### 10.3 性能基线与对照

1. 本轮实测 V3：100、1000、10000 个直接项，纯普通和混排各 32 帧。六种组合都是 scroll 16、paint 16、draw 15、hit 17、semantics 16，新增 build/layout/mount/drop 均为 0。它是访问计数，不是毫秒。
2. 同步复核 V4 固定缓存、V5 远跳、分隔符校准；要覆盖刚进入下一行、跨数个窗口和全量数据变化，不能只测窗口内平移。
3. 单列 `packages/benchmarks`，核对使用 docs 原来的 Div、List、Grid 示例，不另写一份表面相似的负载，不改变两侧的项数、尺寸、缓存和每帧位移。
4. 记录 Flutter 和 Scroll 的帧数、最小、平均、最大 UI 帧耗时；若有逐帧值可另报 P95。注明运行环境、顺序和是否预热。无头 debug 的结果不可冒充用户浏览器或设备的 profile 数据。
5. 最大帧变高时定位是否刚好发生补窗、回收、宽度变化或冷启动；没有逐帧证据不作归因。不得用最小帧或单次平均值宣称整体更快。
6. 最后重跑预览写入和校验；核对 docs 首屏、固定留白和滚动留白、List/Grid 性能按钮、菜单入口与关键词。并行会话生成的预览条目不作为本轮新增功能。

## 11. R9：交付与清理

1. 对照下方文件清单逐项复核。仅因格式化扩大差异的文件缩小修改；不得覆盖并行会话已有代码。
2. 审核示例及测试里每一个新传入的宽高和留白。记录哪些是固定场景夹具、哪些是业务展示；无依据的期望值变更不保留。
3. 查找旧构造、双轴入口、行控制器和未获批准的配置参数；历史 plans 文档保留，不靠删文档消除关键字。
4. 不碰 IDE 字体和 WinLabels；如果仍失败，按已知失败单列，不写成全量通过。
5. 列出文件变化、明确的 API 破坏面、覆盖结果和仍未验证的风险。只有方案一致且相关验收通过后才按仓库规范精确暂存和提交；不提交当前中间态。
6. 清理本次专属临时目录前先核对绝对路径及进程归属，清理后复查。当前暂停意味着下一轮新建独立目录，不复用遗留进程。

## 12. 暂停时的逐文件清单

对照 \`c7fa89f0\`，按工作区差异记录。包含源码、测试、示例与说明，不含本计划本身。
本表是已发生的改动，不是后续改动授权。+ / − 为物理行数，包含 Dart 格式化引起的换行及缩进。

<details>
<summary>docs/docs（7 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `.vitepress/catalog.ts` | 修改 | 2 | 2 |
| `scroll/editor.md` | 修改 | 1 | 1 |
| `scroll/index.md` | 修改 | 32 | 5 |
| `scroll/performance.md` | 修改 | 1 | 1 |
| `scroll/table.md` | 修改 | 1 | 1 |
| `scroll/two-axis.md` | 修改 | 7 | 3 |
| `scroll/virtual.md` | 修改 | 2 | 0 |

</details>

<details>
<summary>docs/lib（18 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `examples/cores/bars.dart` | 修改 | 1 | 1 |
| `examples/cores/changes.dart` | 修改 | 10 | 7 |
| `examples/cores/document.dart` | 修改 | 1 | 1 |
| `examples/div/performance.dart` | 修改 | 7 | 5 |
| `examples/scroll/axes.dart` | 修改 | 10 | 14 |
| `examples/scroll/basic.dart` | 修改 | 3 | 3 |
| `examples/scroll/list.dart` | 修改 | 9 | 6 |
| `examples/scroll/mixed.dart` | 修改 | 1 | 1 |
| `examples/scroll/nested.dart` | 修改 | 1 | 1 |
| `examples/scroll/performance.dart` | 修改 | 1 | 1 |
| `examples/scroll/physics.dart` | 修改 | 1 | 1 |
| `examples/scroll/position.dart` | 修改 | 9 | 7 |
| `examples/scroll/recycle.dart` | 修改 | 1 | 1 |
| `examples/scroll/refresh.dart` | 修改 | 1 | 1 |
| `examples/scroll/single.dart` | 修改 | 10 | 8 |
| `examples/scroll/tiles.dart` | 修改 | 1 | 1 |
| `examples/win_ui/workspace.dart` | 修改 | 1 | 1 |
| `gallery.dart` | 修改 | 1 | 1 |

</details>

<details>
<summary>docs/test（1 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `scroll_test.dart` | 修改 | 11 | 18 |

</details>

<details>
<summary>example/lib（30 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `main.dart` | 修改 | 1 | 1 |
| `src/examples/ide/chrome.dart` | 修改 | 8 | 6 |
| `src/examples/ide/panels.dart` | 修改 | 33 | 27 |
| `src/examples/ide/preview.dart` | 修改 | 1 | 1 |
| `src/examples/win/apps/desktop.dart` | 修改 | 5 | 5 |
| `src/examples/win/apps/documents.dart` | 修改 | 1 | 1 |
| `src/examples/win/apps/gallery.dart` | 修改 | 7 | 7 |
| `src/examples/win/apps/index.dart` | 修改 | 6 | 1 |
| `src/examples/win/apps/tools.dart` | 修改 | 2 | 2 |
| `src/examples/win/layout/index.dart` | 修改 | 2 | 2 |
| `src/examples/win/start.dart` | 修改 | 4 | 4 |
| `src/examples/win/taskbar.dart` | 修改 | 3 | 3 |
| `src/pages/button.dart` | 修改 | 42 | 38 |
| `src/pages/checkbox.dart` | 修改 | 36 | 32 |
| `src/pages/dafeiyu_ui.dart` | 修改 | 49 | 47 |
| `src/pages/drawer.dart` | 修改 | 43 | 39 |
| `src/pages/editor.dart` | 修改 | 4 | 2 |
| `src/pages/home.dart` | 修改 | 2 | 2 |
| `src/pages/input.dart` | 修改 | 85 | 79 |
| `src/pages/radio.dart` | 修改 | 18 | 14 |
| `src/pages/refresh.dart` | 修改 | 4 | 4 |
| `src/pages/rich_text.dart` | 修改 | 20 | 16 |
| `src/pages/selection.dart` | 修改 | 3 | 3 |
| `src/pages/shortcut_test.dart` | 修改 | 31 | 27 |
| `src/pages/slider.dart` | 修改 | 50 | 46 |
| `src/pages/style_transition/dialog.dart` | 修改 | 11 | 9 |
| `src/pages/style_transition/element_dialog_content.dart` | 修改 | 19 | 17 |
| `src/pages/style_transition/index.dart` | 修改 | 35 | 26 |
| `src/pages/switch.dart` | 修改 | 23 | 19 |
| `src/pages/tag.dart` | 修改 | 36 | 32 |

</details>

<details>
<summary>packages/benchmarks/test（6 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `src/cores/scroll/sliver/internal/builder_performance_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/README.md` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/fixture.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/wheel/fixture.dart` | 修改 | 1 | 1 |
| `src/cores/selection/core/overlay_contract_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/perf_guard_test.dart` | 修改 | 2 | 2 |

</details>

<details>
<summary>packages/core_widgets/lib（33 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `src/base_widgets/data/table/view.dart` | 修改 | 42 | 36 |
| `src/base_widgets/data/table/viewport.dart` | 修改 | 6 | 2 |
| `src/base_widgets/data/tree/README.md` | 修改 | 1 | 1 |
| `src/base_widgets/data/tree/tree.dart` | 修改 | 11 | 8 |
| `src/base_widgets/forms/picker/column.dart` | 修改 | 1 | 1 |
| `src/base_widgets/forms/select/panel.dart` | 修改 | 1 | 1 |
| `src/base_widgets/navigation/tabs/strip.dart` | 修改 | 24 | 22 |
| `src/base_widgets/overlays/menu_bar/menu_bar.dart` | 修改 | 10 | 7 |
| `src/base_widgets/overlays/tooltip.dart` | 修改 | 1 | 1 |
| `src/cores/editable/state.dart` | 修改 | 18 | 43 |
| `src/cores/editable/view.dart` | 修改 | 1 | 4 |
| `src/cores/floating_toolbar/index.dart` | 修改 | 2 | 2 |
| `src/cores/menu/shared/panel.dart` | 修改 | 8 | 6 |
| `src/cores/scroll/README.md` | 修改 | 15 | 13 |
| `src/cores/scroll/box/base.dart` | 修改 | 2 | 34 |
| `src/cores/scroll/box/single.dart` | 删除 | 0 | 100 |
| `src/cores/scroll/index.dart` | 修改 | 2 | 4 |
| `src/cores/scroll/internal/host.dart` | 修改 | 115 | 100 |
| `src/cores/scroll/internal/input.dart` | 修改 | 67 | 44 |
| `src/cores/scroll/internal/two_axis_scroll.dart` | 删除 | 0 | 210 |
| `src/cores/scroll/position.dart` | 修改 | 24 | 7 |
| `src/cores/scroll/scroll.dart` | 修改 | 70 | 109 |
| `src/cores/scroll/state.dart` | 修改 | 154 | 12 |
| `src/cores/scroll/viewport.dart` | 修改 | 1 | 2 |
| `src/cores/scroll/virtual/internal/controller.dart` | 删除 | 0 | 38 |
| `src/cores/scroll/virtual/internal/items.dart` | 修改 | 4 | 8 |
| `src/cores/scroll/virtual/internal/layout.dart` | 修改 | 14 | 2 |
| `src/cores/scroll/virtual/internal/render.dart` | 修改 | 27 | 20 |
| `src/cores/scroll/virtual/internal/rows.dart` | 修改 | 3 | 2 |
| `src/cores/scroll/virtual/list.dart` | 修改 | 0 | 4 |
| `src/cores/scroll/virtual/viewport.dart` | 修改 | 128 | 101 |
| `src/widgets/page_view.dart` | 修改 | 41 | 52 |
| `src/widgets/page_view.md` | 修改 | 1 | 1 |

</details>

<details>
<summary>packages/core_widgets/test（88 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `src/base_widgets/data/table/scroll_binding_test.dart` | 修改 | 11 | 5 |
| `src/base_widgets/data/table/table_test.dart` | 修改 | 7 | 7 |
| `src/base_widgets/data/tree/tree_test.dart` | 修改 | 10 | 3 |
| `src/base_widgets/forms/switch_test.dart` | 修改 | 1 | 1 |
| `src/base_widgets/navigation/layout/app_bar_test.dart` | 修改 | 1 | 1 |
| `src/base_widgets/overlays/drawer_test.dart` | 修改 | 3 | 3 |
| `src/base_widgets/overlays/dropdown_test.dart` | 修改 | 1 | 1 |
| `src/cores/div/event/div_test.dart` | 修改 | 2 | 3 |
| `src/cores/div/event/metadata.dart` | 修改 | 1 | 1 |
| `src/cores/div/event/scale_scroll.dart` | 修改 | 1 | 1 |
| `src/cores/div/event/scroll_binding.dart` | 修改 | 1 | 1 |
| `src/cores/div/event/tap_bounds_cancel.dart` | 修改 | 4 | 4 |
| `src/cores/div/event/touch_feedback.dart` | 修改 | 3 | 2 |
| `src/cores/div/event/touch_feedback_hold.dart` | 修改 | 1 | 1 |
| `src/cores/div/render/layout_test.dart` | 修改 | 2 | 2 |
| `src/cores/div/render/render_test.dart` | 修改 | 3 | 3 |
| `src/cores/div/style/internal/cascade/cascade_test.dart` | 修改 | 1 | 1 |
| `src/cores/editable/selection/document_test.dart` | 修改 | 1 | 1 |
| `src/cores/editable/selection/toolbar_scroll_test.dart` | 修改 | 13 | 7 |
| `src/cores/popup/adaptive_test.dart` | 修改 | 1 | 1 |
| `src/cores/popup/content_test.dart` | 修改 | 1 | 1 |
| `src/cores/popup/position_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/axes_test.dart` | 新增 | 198 | 0 |
| `src/cores/scroll/box/multi_test.dart` | 修改 | 33 | 17 |
| `src/cores/scroll/box/single_test.dart` | 修改 | 43 | 24 |
| `src/cores/scroll/internal/smooth_pointer_scroll_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/internal/smooth_scroll_test.dart` | 修改 | 7 | 6 |
| `src/cores/scroll/internal/viewport_decorator_test.dart` | 修改 | 4 | 15 |
| `src/cores/scroll/internal/wheel_handoff_test.dart` | 修改 | 8 | 8 |
| `src/cores/scroll/parameters_test.dart` | 修改 | 15 | 20 |
| `src/cores/scroll/physics_test.dart` | 修改 | 2 | 2 |
| `src/cores/scroll/refresh/android_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/refresh/ios_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/refresh_test.dart` | 修改 | 7 | 7 |
| `src/cores/scroll/scroll_test.dart` | 修改 | 21 | 19 |
| `src/cores/scroll/scrollbar_binding_test.dart` | 修改 | 15 | 11 |
| `src/cores/scroll/scrollbar_test.dart` | 修改 | 33 | 33 |
| `src/cores/scroll/semantics_test.dart` | 修改 | 12 | 12 |
| `src/cores/scroll/state_test.dart` | 修改 | 38 | 41 |
| `src/cores/scroll/two_axis_binding_test.dart` | 修改 | 35 | 32 |
| `src/cores/scroll/virtual/geometry_test.dart` | 修改 | 13 | 14 |
| `src/cores/scroll/virtual/grid_recycler_test.dart` | 修改 | 3 | 3 |
| `src/cores/scroll/virtual/grid_tracks_test.dart` | 修改 | 2 | 2 |
| `src/cores/scroll/virtual/internal/layout_regression_test.dart` | 修改 | 4 | 4 |
| `src/cores/scroll/virtual/internal/modes_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/internal/recycler_natural_size_test.dart` | 修改 | 6 | 6 |
| `src/cores/scroll/virtual/internal/recycler_parked_layout_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/internal/recycler_text_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/internal/recycler_wrapper_reuse_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/list_lifecycle_regression_test.dart` | 修改 | 2 | 4 |
| `src/cores/scroll/virtual/list_recycler_test.dart` | 修改 | 2 | 2 |
| `src/cores/scroll/virtual/list_test.dart` | 修改 | 2 | 2 |
| `src/cores/scroll/virtual/masonry_boundaries_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/masonry_recycler_stability_test.dart` | 修改 | 1 | 1 |
| `src/cores/scroll/virtual/segments_test.dart` | 修改 | 13 | 17 |
| `src/cores/scroll/virtual/window_test.dart` | 修改 | 4 | 4 |
| `src/cores/scroll/virtual/work_test.dart` | 修改 | 6 | 7 |
| `src/cores/selection/box/selection_test.dart` | 修改 | 4 | 4 |
| `src/cores/selection/core/auto_scroll_controller_test.dart` | 修改 | 4 | 4 |
| `src/cores/selection/core/auto_scroll_stability_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/core/chrome_decouple_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/core/chrome_layer_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/core/nested_layer_matrix_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/core/observer_binding_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/core/overlay_channel_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/basic_test.dart` | 修改 | 3 | 3 |
| `src/cores/selection/docs/composition_regression_test.dart` | 修改 | 2 | 2 |
| `src/cores/selection/docs/context_menu_test.dart` | 修改 | 2 | 2 |
| `src/cores/selection/docs/document_scope_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/drag_continuity_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/enabled_and_eager_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/event_claim_test.dart` | 修改 | 2 | 2 |
| `src/cores/selection/docs/geometry_cache_test.dart` | 修改 | 3 | 3 |
| `src/cores/selection/docs/mobile_drag_follow_point_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/nested_selection_view_test.dart` | 修改 | 3 | 3 |
| `src/cores/selection/docs/reparent_paint_contract_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/replaced_range_repro_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/resolver_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/scroll_suppress_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/scrollbar_test.dart` | 修改 | 2 | 2 |
| `src/cores/selection/docs/snapshot_restore_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/text_resolver_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/touch_test.dart` | 修改 | 1 | 1 |
| `src/cores/selection/docs/virtual_mounted_selection_test.dart` | 修改 | 25 | 23 |
| `src/cores/selection/docs/virtual_test.dart` | 修改 | 6 | 8 |
| `src/widgets/page_view_pointer_test.dart` | 修改 | 1 | 1 |
| `src/widgets/page_view_test.dart` | 修改 | 4 | 4 |
| `src/widgets/touch_action_test.dart` | 修改 | 1 | 1 |

</details>

<details>
<summary>packages/material2_ui/README.md（1 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `` | 修改 | 2 | 2 |

</details>

<details>
<summary>packages/material2_ui/example（7 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `lib/main.dart` | 修改 | 52 | 47 |
| `lib/src/examples/drawer.dart` | 修改 | 1 | 1 |
| `lib/src/examples/dropdown.dart` | 修改 | 15 | 13 |
| `lib/src/examples/scroll.dart` | 修改 | 1 | 1 |
| `lib/src/widgets/demo_code.dart` | 修改 | 7 | 2 |
| `test/form_interactions_test.dart` | 修改 | 1 | 1 |
| `test/form_viewport_test.dart` | 修改 | 36 | 32 |

</details>

<details>
<summary>packages/material2_ui/lib（5 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `material2_ui.dart` | 修改 | 0 | 2 |
| `src/components/feedback/dialog.dart` | 修改 | 16 | 11 |
| `src/components/form/calendar.dart` | 修改 | 1 | 1 |
| `src/components/form/date_picker.dart` | 修改 | 2 | 2 |
| `src/components/form/time_picker.dart` | 修改 | 2 | 2 |

</details>

<details>
<summary>packages/material2_ui/test（7 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `dialog_test.dart` | 修改 | 6 | 3 |
| `dialog_viewport_test.dart` | 修改 | 1 | 1 |
| `drawer_test.dart` | 修改 | 7 | 1 |
| `layout_test.dart` | 修改 | 1 | 1 |
| `src/app/components_test.dart` | 修改 | 6 | 6 |
| `tooltip_scroll_test.dart` | 修改 | 15 | 13 |
| `tooltip_test.dart` | 修改 | 9 | 7 |

</details>

<details>
<summary>packages/win_ui/example（32 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `lib/src/apps/calculator.dart` | 修改 | 1 | 1 |
| `lib/src/apps/calendar.dart` | 修改 | 92 | 86 |
| `lib/src/apps/edge_pages.dart` | 修改 | 137 | 127 |
| `lib/src/apps/photo_gallery.dart` | 修改 | 25 | 21 |
| `lib/src/apps/photo_viewer.dart` | 修改 | 2 | 2 |
| `lib/src/apps/run.dart` | 修改 | 6 | 2 |
| `lib/src/apps/terminal.dart` | 修改 | 28 | 23 |
| `lib/src/controls/documents.dart` | 修改 | 1 | 1 |
| `lib/src/controls/gallery.dart` | 修改 | 56 | 54 |
| `lib/src/controls/navigation.dart` | 修改 | 46 | 44 |
| `lib/src/desktop/clipboard.dart` | 修改 | 27 | 23 |
| `lib/src/desktop/game_bar.dart` | 修改 | 34 | 29 |
| `lib/src/desktop/quick_actions.dart` | 修改 | 15 | 13 |
| `lib/src/desktop/search.dart` | 修改 | 46 | 41 |
| `lib/src/desktop/start.dart` | 修改 | 19 | 14 |
| `lib/src/desktop/task_view.dart` | 修改 | 1 | 1 |
| `lib/src/desktop/tiles.dart` | 修改 | 37 | 31 |
| `lib/src/desktop/tray.dart` | 修改 | 12 | 10 |
| `lib/src/desktop/window_picker.dart` | 修改 | 1 | 1 |
| `lib/src/explorer/icons.dart` | 修改 | 1 | 1 |
| `lib/src/explorer/panes.dart` | 修改 | 41 | 29 |
| `lib/src/explorer/ribbon.dart` | 修改 | 15 | 7 |
| `lib/src/host/locations.dart` | 修改 | 2 | 2 |
| `lib/src/host/performance.dart` | 修改 | 2 | 2 |
| `lib/src/projects/project_files.dart` | 修改 | 15 | 13 |
| `lib/src/settings/app.dart` | 修改 | 46 | 41 |
| `lib/src/settings/pages.dart` | 修改 | 19 | 11 |
| `lib/src/tasks/actions.dart` | 修改 | 1 | 1 |
| `lib/src/tasks/performance.dart` | 修改 | 23 | 18 |
| `lib/src/tasks/properties.dart` | 修改 | 25 | 20 |
| `lib/src/tasks/resource_charts.dart` | 修改 | 1 | 1 |
| `lib/src/tasks/resources.dart` | 修改 | 13 | 11 |

</details>

<details>
<summary>packages/win_ui/lib（10 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `src/controls/flyout.dart` | 修改 | 1 | 1 |
| `src/controls/list_box.dart` | 修改 | 2 | 2 |
| `src/controls/navigation_view.dart` | 修改 | 11 | 6 |
| `src/controls/scroll_strip.dart` | 修改 | 1 | 1 |
| `src/controls/search_box.dart` | 修改 | 1 | 1 |
| `src/windows/dialog.dart` | 修改 | 3 | 1 |
| `src/windows/property_sheet.dart` | 修改 | 7 | 2 |
| `src/windows/task_dialog.dart` | 修改 | 4 | 2 |
| `src/windows/wizard.dart` | 修改 | 4 | 2 |
| `win_ui.dart` | 修改 | 0 | 2 |

</details>

<details>
<summary>packages/win_ui/test（1 个文件）</summary>

| 相对该目录的路径 | 动作 | + | − |
| --- | --- | ---: | ---: |
| `controls/scroll_frame_test.dart` | 修改 | 7 | 7 |

</details>

---

## 附录：最初实施前的 A0–A7 原文（只作追溯，不代表全部完成）

### Scroll 统一容器与约束重构执行计划

基线：da25d96b。上一轮 PLAN.md / BASELINE.md 是历史记录，不用本轮的规则改写以前的数据。
本轮顺序为 A0 → A1 → A2 → A3 → A4 → A5 → A6 → A7。各阶段按下面的契约实施，跨文件的编译验证集中在调用方迁完之后。只动滚动链路、实际消费者、关联测试及文档，不借机修别的组件。

### A0　冻结接口和验收边界

- 公开入口只有 Scroll。保留 StatefulWidget、GlobalKey<ScrollState>、不建立依赖的 Scroll.of / maybeOf。
- 单一构造，required List<Widget> children；空列表合法。相邻直接成员之间才加 spacing，无首尾间距。去掉 Object child、运行时类型分流、Scroll.padding、center、anchor、shrinkWrap 和 viewportDecorator。
- Axis? scrollAxis = .vertical，overflowX / overflowY 默认 false。不设 ScrollMode、reverseX、reverseY。保留原有主轴 reverse 和 RTL，不用它们决定是否允许溢出。builder(context, viewport) 插在滚动容器和视口之间，滚动条在外层，实际测量使用包装后的约束。固定留白/对齐放这里；需随内容移动的留白包在内容上，虚拟段不藏进普通布局。
- 主轴像素 API（initialPixels、offset、jumpTo、animateTo 等）不破坏现有单轴调用。State 补充二维读数、按坐标定位和相对移动、停止、监听。控制逻辑复用位置、物理和现有通知，不引入新控制器。虚拟行命令最后单独核对能否完整并入 State。

### A1　合并宿主和输入

- 删除公开 TwoAxisScroll 以及独立 ScrollHost Widget；不通过创建一个没挂载的 Widget 传配置。使用同一个 State 生命周期管理主轴、可选副轴、作用域、焦点、恢复和释放。仅在有第二方向时分配第二个位置，动态切换时解绑旧监听、停止旧动作。
- 业务层不用传控制器。页、表格、树和编辑器需要的已有驱动、宽度测量或自定义视口保留为库内部适配，不扩展成第二套公开滚动入口。
- 明确轴只注册对应拖动；null 用自由拖动的两个分量，各自结算位移、速度、取消及惯性。滚轮、触控板信号、键盘、滚动条和编程定位可用有范围的副轴。保留主轴同轴嵌套交接、刷新、越界效果和语义。

### A2　统一内容布局

| scrollAxis | 内容流 | 普通子项 X 上限 | 普通子项 Y 上限 | 正文拖动 |
| --- | --- | --- | --- | --- |
| .vertical | 纵向 | 视口可用宽，overflowX 时放开 | 不限 | 仅 y |
| .horizontal | 横向 | 不限 | 视口可用高，overflowY 时放开 | 仅 x |
| null | 纵向 | 不限 | 不限 | x 和 y 同时 |

1. 去掉旧单盒与分段两条入口，复用一个视口与区段索引。普通项全部挂载和布局，主轴累加尺寸和间距，交叉轴取最大值；最终视口按父约束 constrain 内容尺寸，紧约束服从父级，松约束短内容自然收缩。只绘制、命中和提交可见语义，单个普通项保留固有尺寸查询。
2. 由内容与最终视口尺寸差分别计算行程，不由拖动枚举判断是否出滚动条。副轴位移同时用于绘制、命中、坐标变换和显露。内容、约束或模式改变时纠偏，不让每帧平移退化为全量布局。
3. 只有实际虚拟段要求有限主轴窗口；主轴无限时明确报错，不回退全量。VirtualGrid 等按视口的有限交叉轴预算排轨道，不能把相邻普通项溢出的无限约束传进去。保留缓存、变高定位、锚点、刷新和贴尾。

### A3　迁移调用方和已有测试

- 全工作区迁移 Scroll(children: …)、scrollAxis、builder。普通滚动内容留白与固定留白区分；保留原布局、间距、key、缓存和顺序，禁止用全量 Column 替换虚拟段。
- 移除旧双轴入口及导出。表格、编辑器、树默认垂直并按需 overflowX；换行关闭横向溢出；页面继续按翻页轴。只有真正的平面拖动示例和专项测试设 null。
- 旧 API 专项断言改为对应新契约；不降低性能、稳定性、混排和交互断言。静态分析定位遗漏。

### A4　行定位归属

- 核对 VirtualListController 的定位、可见性、插删锚点、取消、未挂载与卸载行为。能以单个 ScrollState 等价表达时移除控制器、导出和注入点；多列表通过直接虚拟列表的 Key 消歧，不猜第一个，不跨嵌套 Scroll。复用原有定位和窗口算法，不维护平行的行缓存。
- 迁移编辑器、示例和回归用例；检查单段、多段、离屏段与卸载后的调用。

### A5　专项验证

- 覆盖 300×500 父约束下 300×1000、500×1000、短内容、无限主轴普通项、非法虚拟段、有限网格、横向对称、两轴同拖和明确方向不串轴。
- 覆盖 builder 内外约束/读取 State、动态切换、副轴校正与监听、滚轮/键盘、滚动条、虚拟定位和插删。先跑受影响子集；每个子集最长 10 秒，超时核对记录的 PID、启动时间、命令行和父子关系，只清理本次进程并复查。
- 复跑普通/混排工作量、固定缓存与远跳测试。以真实计数判断有无全量退化，不把单次最值当结论。

### A6　文档与示例

- 同步 README、现行文档、演示代码和导航。明确约束表、固定与随内容留白、自由拖动与交叉溢出区别。保留 docs 与本地基准共用的 List/Grid 实测场景。使用 docs 的 tool/previews.dart --write 和 --check，仅保留本轮关联产物。

### A7　完整验收与提交

- 格式化涉及的 Dart，检查残留入口和差异。根目录及八个成员做静态分析；无头全量回归七个常规成员，packages/benchmarks 已获授权，单列长测结果。与上轮非滚动失败分开列，不修无关代码，不放宽断言。
- 记录结果、代码规模和未覆盖风险，复查进程并删除专用临时目录。精确暂存本轮改动，按仓库惯例用 Conventional Commits 中文提交。
