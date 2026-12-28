# const Div() 首次挂载：从构建到存活堆

> 这是旧版空盒的历史调查，不是 StyleEngin 重构后的 Profile 数据。当前组件从[建盒前求值](../../../../../../core_widgets/lib/src/cores/div/element/style.dart)开始，另见[解析入口](../../../../../../core_widgets/lib/src/cores/div/style/engin/README.md)、[100 节点首挂基准](style_engin/README.md)和[堆对账](style_engin/HEAP.md)。

[基准入口](first_mount_test.dart) · [堆观察进程](observer.dart) · [进程摘要](samples.jsonl) · [按类直方图](classes.jsonl) · [虚拟列表复测方法](../get_var/VIRTUAL_MOUNT.md)

**建议先做无内容叶子的空级联与布局短路，再瘦身常驻实例。** 这两条短路在独立副本中验证了性能假设，尚未修改正式运行时。现有 [mount_allocation_test.dart](../mount_allocation_test.dart) 的“零分配”指特定协作体，不是整个节点零分配。

## 1. 测量边界

- 基线是 `2257b21`，与 `d02f8e8` 的 Div 运行时代码一致。Windows x64，Flutter 3.50.3 / Dart 3.14.3，flutter_tester Debug/JIT，语义树更新关闭。不是设备 Profile、Release 或 GPU 光栅时间。
- 用常驻 Directionality → ValueListenableBuilder → Column，预先创建同长的 Widget 列表。每轮先卸载上一批到空 Column，另起一帧切入新的 0 / N 个子节点。对照分别为换一棵空 Column、`const SizedBox()`、`const Div()`。Widget 是复用的 const 声明，Element 和 RenderObject 每次为新，旧行退场不计入。测的是**预热后新节点的边际首次挂载**，不含创建 Dart VM、首个静态字段初始化或构造业务 Widget 的成本。
- Column 宽有界、高无界，裸行实际 Size.zero。另测 48 × 8 有尺寸行、带 Widget 子树、显式空 Style 和继承父样式，不能把空行结果当作有内容的真实首屏。深度组把 48 层常驻 Padding 加在 Column 之上，不在行内创建。
- **时间**：N=128（带子树为 64），每组先走一遍，再丢弃四轮，取 15 轮 P50。逐轮交替顺序，主对照再独立反序启动。计时含切换 ValueNotifier 和一次 pump。build、layout、frame 分别截止到对应 EnginePhase，**均从头开始累计**；短帧在计时外补全；不同进程的中位数不能直接相减当作精确分项。
- **对象**：独立进程使用回环 VM Service；不在被测 isolate 解析堆直方图。不计时，先多预热六轮，另预热一轮采样协议。批量模式下，每组分别在请求 GC 后取 B、挂载后未请求 GC 取 M、再次请求 GC 后取 L。按类统计 `instancesCurrent` / `bytesCurrent` 的 M−B、L−B，各列扣除同进程空树对照后除 N。中间观测到 GC 的样本作废，最多重挂一次；结束未观测到 GC 也不采信。早期退出超时、发生 GC 而未通过校验的进程均未入表。
- M−B 是未观察到中间 GC 时的**净新增近似**，不是精确累计分配计数。L−B 是**存活堆增量**，不是单对象独占内存、进程 RSS 或泄漏。含框架、绑定、JIT、通用集合与采样协议噪声。按类字节是对象本身大小，不含其引用子图。按类名汇总（可能同名），批量类明细只列至少一个计数绝对值 ≥8 的项（单节点模式 ≥1），总数用未截断的所有类计算。

## 2. 裸行到底执行什么

| 阶段 | 实际路径与工作 | 已避开的工作 |
|---|---|---|
| 创建 | [Div.createElement / createRenderObject](../../../../../../core_widgets/lib/src/cores/div/div.dart) 各一次。构造 DivElement、RenderDiv，绑定宿主，读取最近 StyleDependencyScope 一次，记录样式父级。 | 没有独立 State、样式包装、变量订阅；无样式不订阅明暗、断点或物理像素。 |
| 插入、attach | [RenderDiv.attach](../../../../../../core_widgets/lib/src/cores/div/render/render.dart) 经 super.attach，初始化部分 Flutter 语义状态；检查逻辑与物理父链、取父快照。无逻辑宿主也会向上查找物理继承者。 | 普通首挂初始变量表无变化，不会遍历子树传播变量。 |
| 首次级联 | [_reresolve → CascadeTick.tick](../../../../../../core_widgets/lib/src/cores/div/style/internal/cascade/tick.dart) → 旧 StyleResolver（现 [StyleEngin.evaluate](../../../../../../core_widgets/lib/src/cores/div/style/engin/engin.dart)） → [ResolvedStyleBuilder](../../../../../../core_widgets/lib/src/cores/div/style/engin/builder.dart)。每行 1 次 tick、1 次 build，4 组字段借用已有常量，仍生成新快照。空掩码仍经过位运算、空字段迭代和结果 record；提交还会检查透明度、继承、裁剪和损伤。 | 不分配三个字段缓冲、动画驱动、关键帧播放器；不扫描一份不存在的 Style。 |
| Element 收尾 | [DivElement.mount](../../../../../../core_widgets/lib/src/cores/div/element/element.dart) 在 super.mount 之后同步焦点、解析并同步 child。null → null 也经过内容分支。 | 无 GlobalKey、StyleDependencyScope、焦点状态、文本引擎、内容绑定。Widget 子节点不是此路径。 |
| 首次布局 | [performLayout](../../../../../../core_widgets/lib/src/cores/div/render/render.dart) 1 次。[盒模型](../../../../../../core_widgets/lib/src/cores/div/render/box_insets.dart) 计算边距、两轴约束、参考尺寸、内容及最终尺寸。无界高度也会尝试向上查找参照。[溢出命中](../../../../../../core_widgets/lib/src/cores/div/render/hit_bounds.dart) 在 attach 和布局各标记一次。 | 无文本排版和真实子节点布局。 |
| 首帧绘制 | paint 入口首次检查像素对齐、控制器及空绘制分类，空盒只需走内容分支。 | 无背景、阴影、滤镜资源或 PaintController。语义开关关闭不代表 Flutter 不会创建语义配置。 |

## 3. 一个空 Div 的对象账

### 先验证 N=1：第一次使用与第 N 次挂载不同

`coldA / coldB` 在两个新 flutter_tester 进程中只预热宿主与采样协议，正反序首次挂一个 Div，无之前的 Div 样本、无 GC 重试。实际为 1 次级联、1 次 builder.build、1 次布局。两次出现完全一致的以下类增量（GC 前 / GC 后）：

| 类 | 首个 Div | 单行重复挂载的边际值 | 说明 |
|---|---:|---:|---|
| DivElement、RenderDiv | 各 1 / 1 | 各 1 / 1 | 必需对象 |
| ResolvedStyleBuilder、_BoxLayout | 各 1 / 0 | 各 1 / 0 | 临时对象 |
| ResolvedStyle | 2 / 2 | 1 / 1 | 首次还触及 initial 快照 |
| FieldMask | **62 / 5** | **5 / 0** | 组掩码首次初始化与每次空掩码运算必须分开 |
| TransitionField | 53 / 53 | 不再按行生成 | 字段枚举初始化 |
| DivState | 11 / 11 | 不再按行生成 | 枚举不是 11 个状态订阅 |

[组掩码构建](../../../../../../core_widgets/lib/src/cores/div/style/engin/field_spec.dart) 用 fold 逐字段 setBit；三组共 53 个字段。加上 [首挂合成位](../../../../../../core_widgets/lib/src/cores/div/style/internal/cascade/tick.dart) 的两个 bit、一个 or、空掩码和常规五次计算，与 62 个观测值吻合。C 原型的 `coldBothA / coldBothB` 中 FieldMask 为 **1 / 1**，没有本轮 TransitionField、builder、_BoxLayout 增量；两个 ResolvedStyle 仍出现，但改为一次性初始与已提交默认快照，后续无需每行分配。**这是延迟初始化，不是永远消灭字段元数据。**

N=1 首次调用还会引入大量 JIT 代码、类型和字段元数据；反序甚至出现官方控件净变化为负的情况，因此单次只解读可识别的具体类，绝不将该次进程总差当作一个节点的大小。

### 再测批量：每行新增多少

四个主进程，N=64，每进程只采一批新节点。下表是四次归一化结果的中位数，最后一列已按本进程的 control 校准。分数来自差分和归一化，并非一个节点真的持有小数个对象。

| 声明 | GC 前净新增对象 / 行 | GC 前字节 / 行 | GC 后净增对象 / 行 | GC 后字节 / 行 |
|---|---:|---:|---:|---:|
| const SizedBox() | 214.23 | 8,948 | 25.35 | 2,053 |
| const Div() | 325.53 | 12,498 | 28.71 | 2,632 |

裸 Div 四轮 GC 前 321.73–327.86 个，GC 后 27.25–29.22 个。**不要把约 326 个说成 Div 自己的常驻对象。** N=32 交叉复测为 442.19 / 29.63；未优化的装箱、JIT 时点和小样本的固定成本会显著扭曲前一列。因此同时核对稳定可归因的类，不能只看总数。

### 存活的主体是什么

以 bareA、bareB 的同类实例数和大小为准，另两次复测有一轮两边的 GrowableList 各少了一个（整批），不影响以下差额。以下为按类可识别的主体，不是沿对象引用图求 retained size。

| 对象 | Div 每行 | SizedBox 每行 | 说明 |
|---|---:|---:|---|
| Element | 1 × 224 B | 1 × 160 B | DivElement 对 SingleChildRenderObjectElement |
| 渲染对象 | 1 × 640 B | 1 × 240 B | RenderDiv 对 RenderConstrainedBox，含父类字段 |
| 已提交快照 / additionalConstraints | 1 × 48 B | 1 × 48 B | ResolvedStyle 与 BoxConstraints；target 和 committed 共用一份快照 |
| Size、Offset | 4 × 32 B | 1 × 32 B | Div 留一个 Size、三个 Offset；Flutter 对照只留一个 Offset |
| 两边共有的其他主要类 | 约 21 个 / 1,504 B | 约 21 个 / 1,504 B | 见下 |
| 可识别小计 | **28 个 / 2,544 B** | **25 个 / 1,984 B** | 约 +3 个 / +560 B。另有共享容器容量、JIT 和其他净变化。 |

双方共有的约 21 个包括：3 个 Map、4 个 GrowableList、1 个调试尺寸、布局缓存外壳、FlexParentData、LayerHandle、语义配置及其 provider 和渲染语义对象各 1 个、5 个 AttributedString、DebugCreator 和 IndexedSlot。类型直方图不能单独证明每个通用集合的所有者。Flutter 自己在 RenderObject.attach 中也读取语义配置。共有项不能全压到 Div 头上。

**常驻差额的主体是实例大小。** Element 和 RenderObject 两项合计多 464 B（占上述 560 B 差额约 83%），其中 RenderDiv 多 400 B。可空字段不等于已创建对象，若要继续降留存，需要减少冷字段占用，而不是为每个 null 再加一层包装。

### 消失的临时对象是什么

下列计数来自主组的类直方图、分阶段对照和源码交叉检查，均按行归一化。

| 路径 | 裸 Div 首次挂载 | GC 后 |
|---|---|---|
| 默认级联 | 1 个 ResolvedStyleBuilder、1 个 ResolvedStyle、5 个 FieldMask | 只留 1 个 ResolvedStyle |
| 空字段枚举 | 相比官方多 1 个同步生成器 iterable、1 个 iterator，约 2 个挂起状态、1 个级联返回 record | 这些增量消失 |
| 盒模型 | 1 个 _BoxLayout、两个轴 record；两组约束参与计算 | _BoxLayout、轴 record 消失；没有每行额外留一份 BoxConstraints |
| 中间几何 | 相比官方多 2 个 Size、4 个 Offset | 多 1 个 Size、2 个 Offset |
| 调试运行时 | N=64 主组比官方多约 72 个 _Double、11 个闭包、6 个 Context | 未观察到逐行留存；不能外推 AOT 对象数 |

已按需创建且裸行观测为 0：变量依赖源、状态源、焦点协作体、动画驱动、事件派发器、文本引擎和绘制控制器。保留这些现有门槛。不要用“每行多 72 个 _Double”去推导有 72 处应该手动改写的 double 变量。

## 4. 首次挂载时间与场景对照

时间单位 ms，取不同进程的 P50 范围。下面比较的是新建 128 个真实行节点的**整批**，没有把平均值当成单节点耗时分布。

| 累计截止点 | 空 Column | SizedBox | Div | 进程 |
|---|---:|---:|---:|---|
| build（含插入与 attach） | 0.164–0.189 | 1.421–1.508 | 3.878–4.397 | tbA、tbB、recheckBuild |
| layout | 0.167–0.171 | 1.695–1.884 | 4.971–5.354 | tlA、tlB |
| 完整 frame | 0.229–0.306 | 1.859–2.241 | 5.240–6.313 | tfA、tfB、recheckA、recheckB |

构建结束时已经出现明显差距。裸行 build 的堆测量约 96 个净新增 / 5,901 B；直到 layout 才看到 _BoxLayout 和大批数值装箱。按 48 层 Padding 加深常驻祖先后，完整帧为 4.657–4.794 ms，**未测出可靠的深度惩罚**。源码里确实有查祖先循环，不意味着应马上增加逐节点祖先缓存。

| 额外负载 | 现象 | 判断 |
|---|---|---|
| 显式 const Style() | 仍有 1 builder、1 快照、5 掩码；完整帧 5.669 ms | 可复用声明扫描缓存，但不是零级联；该轮不代表循环 new Style() |
| 继承字号和 13 个变量 | 每行 6 个掩码、0 变量源、0 复制表项；完整帧 5.754 ms | 父表宽度不是首要瓶颈；本轮没有 getVar 读者 |
| 48 × 8 非零盒 | 每行另有 1 个 224 B 的 BoxStyleBuffer、1 个 224 B 的 ResolvedBox、2 个 32 B 的 Dimension，共 8 个掩码；完整帧 7.963 ms | 后三件值对象留存，缓冲不留存。优先评估 const 尺寸声明的预编译 |
| 包住 SizedBox() | 每个父 Div 多一个 LabeledGlobalKey、StyleDependencyScope、_DependencyElement，三项合计 240 B，另有继承表等；同形对照 GC 后相差约 10 个对象 / 991 B | N=32 堆测量；N=64 计时为 5.863 ms 对 1.600 ms。不应把此成本套给裸叶 |

额外负载各单轮，仅用来定位后续方向。裸叶即使 child 为 null 也要先允许子类 resolveContent；不能绕过有内容的子类或阻断语义宿主。

## 5. 两轮交叉实验

[仅空级联短路](cascade.patch) 和 [空级联 + 首次空布局短路](both.patch) 是从同一基线出发的**互斥实验补丁**，不是生产变更。A → B → C → A，再以 C → B 反转原型顺序。每个阶段完整帧、堆各有正反两次独立进程，每个实现共四次。时间与堆是分开运行的。

| 实现 | 整批完整帧 P50 范围 | 四次 P50 中位数 | 扣空树后 µs/行 | GC 前对象 / 行 | GC 前 B / 行 | GC 后对象 / 行 |
|---|---:|---:|---:|---:|---:|---:|
| A 原版 | 5.240–6.313 | 5.462 ms | 40.80 | 325.53 | 12,498 | 28.71 |
| B 仅短路空级联 | 4.285–4.433 | 4.395 ms | 32.37 | 308.23 | 11,554 | 27.49 |
| C 再短路空盒布局 | 3.872–3.980 | 3.941 ms | 28.88 | 199.20 | 8,961 | 25.49 |

相对原版，B 的整批帧中位数下降约 19.5%，C 下降约 27.9%；C 的 GC 前对象增量下降约 38.8%。同期官方空盒时间中位数为 1.947、2.011、2.009 ms，原型仍有明显差距。单看对象数最显著的是布局，单看耗时本机优先级更高的是级联。

- B 用独立的已提交默认快照。一批 64 行少 64 个 builder、64 个独立快照、320 个 FieldMask，空枚举也消失。
- C 保留布局脏标记和参考尺寸处理；额外少 64 个 _BoxLayout，首挂每行少约 82 个调试装箱、2 个轴 record、4 个 Offset、2 个 Size。长期可明确归因的节省只有快照 48 B 和 2 个 Offset 共 64 B，即约 112 B/行，不应拿临时分配降幅代替长期内存降幅。
- 这些数字只覆盖无样式、无继承父快照、无内容的 Column 叶子。attach 早于子树安装，B 不能仅凭 firstChild 为空推断最终一定没有子树。C 的布局守卫会重新判断实际内容。原型没有跑完整语义回归，不能直接用于真实业务，也不能直接预测虚拟滚动帧率。

## 6. 正式实现建议（按收益与风险排序）

### P0a：先去掉空级联的临时工作

1. 在 [tick](../../../../../../core_widgets/lib/src/cores/div/style/internal/cascade/tick.dart) 清理已有动画后，若无需动画且 iterMask 已空，直接返回当前目标与空掩码，不再算五次位运算或创建空迭代器。**仍要提交变量变化**，字段掩码为空不代表变量不变。
2. 无声明时先投影继承值。无父、无预提交/强制过渡/动画、无特殊内容时可复用独立的默认已提交快照；有父时只继承允许的字段，从 initial 开始普通盒。只在继承文字、继承盒、普通盒、变量四组都能借用时才复用完整快照，否则直接构造所需快照，无须分配 builder。
3. **不能直接复用 ResolvedStyle.initial**。当前 tick 用它的身份表示初次提交，错误复用会让后续设置宽高或背景时仍走初挂过滤。应明确区分“尚未提交”与“已提交默认值”，或如原型用不与 const 合并的 static final 实例。保留文字五项重置（装饰线、文字背景、软换行、溢出、最大行数）、变量稳定化、Portal 和换父传播。
4. 验收：根裸叶的 builder、独立 ResolvedStyle、FieldMask、空迭代增量降至 0。覆盖从空到宽高/背景/动画再回空、插入 Widget、预装子树、初挂前手工提交、GlobalKey 换父、二次 attach、主题和变量单独更新。届时同步修正 [cascade_work_test](../style/cascade/cascade_work_test.dart) 的固定 builder 次数，改为结构预算 + 结果断言。

### P0b：给空叶走最短布局

- 首轮只纳入实际叶子、初始盒、无 padding 移交、无待求 auto 动画快照的情况。使用约束最小尺寸、共享 Offset.zero，仍要维护尺寸参照、命中脏位和 RenderBox.size。不要把“无样式”误写成“无子节点”。
- 后续才扩到反复布局、dry layout 和有子节点的代理盒。处理从有样式退回默认时的旧原点、像素吸附、语义框、百分比后代、对齐和溢出命中。对约束松紧、非零最小宽高、单轴无界、干湿布局结果建对照。
- 只有对应轴 width/min/max 或 height/min/max 确实用 percent/calc 时才考虑无界轴祖先查找；不能照抄依赖 hasSize 的重排判断到第一次布局。不要按祖先已 dirty 就截断命中代理登记。
- 验收：最小叶子不创建 _BoxLayout、两轴记录和两组临时约束；普通有内容布局必须回退；与原路径分别随机对照尺寸、基线、参考值和命中结果。

### P1：把收益带到真正的虚拟行

- 非零定高行比空叶更重要。对无变体且只改普通盒字段的 const Style，优先复用已解析的像素 Dimension，再验证共享 ResolvedBox 是否值得。只在已有 StyleSpec 按需编译，禁止为每个节点加缓存；动态尺寸、动画和变体必须有回退。
- 默认盒的零绘制分类可复用 ResolvedBox.initial；保持已有控制器的销毁、裁剪、滤镜、阴影及图片资源路径。可把 render 的调试布局计数增量挪入 assert，先确认调试 getter 合约。
- Widget 子树单独评估作用域和 Key。不能因为当前没有订阅者就删除范围：子组件稍后可调用 Div.of，动态引入 Focus 也要保持子树 State 和 OverlayPortal。只在证明挂点稳定且保留换父/退订语义后考虑去掉 Key；不为裸叶增加字段补偿。
- 复跑 [虚拟列表](../get_var/virtual_mount_test.dart) 的纯继承、13 键、局部加 1 键、混读 10 键，并补上真实卡片、文字、图片和默认缓存。原型条件不覆盖这些路径，不能直接套用 27.9%。

### P2：压缩常驻体积

用类直方图核对每次布局变更的效果。按共现关系评估动画/主题过渡、选区/焦点、少用内容状态的可空字段，将多个冷字段收到**已经需要时才创建**的对象里；别把一个 nullable 字段变成一个额外分配。观察 RenderDiv 和 DivElement 的实际实例大小而不是字段个数。裸行、带事件、动画、文本、混合内容要同时测，检查 detach 和 dispose 后是否残留。

### 合入门槛

每步独立提交、可单独复测。结构测试断言对象数上限、实际几何和精准更新，时间不设 Debug CI 硬门槛。对核心包、Material2、根集成与基准包跑回归。最后在同一目标设备上用 Profile 分别测真实列表首屏和持续滚动，交替版本顺序，报告构建与光栅 P50/P95、GC 次数和掉帧率。若只有 Debug 改善、复杂行回退或生命周期不一致，应收窄适用条件而不是默认启用。

## 7. 复现

`samples.jsonl` 的 50 行对应 50 个成功进程：27 个时间、19 个批量堆、4 个单节点堆。work 为 Div 组 [级联, builder, 布局]；p50us 是整批微秒；total 每组为 [GC 前净新增个数, 字节, GC 后净增个数, 字节]，未扣空对照。例：bareA 的 Div 对象数为 (22,935 − 2,247) / 64 = 323.25。`classes.jsonl` 按 run + name 对应堆组，顺序同上。样本按用途分批，单节点和交叉规模不混入主组；采样器后续增加了握手/超时检查，复测保留最初与复测两轮。未携带 VM 地址、设备标识或日志。

在仓库的 packages/benchmarks 目录运行。默认只计时，不需要服务。显式测堆使用本机 Flutter SDK 自带 Dart，需让 FLUTTER_ROOT 指向该 SDK；不同于 Flutter 自身生成的项目目录。先运行 flutter pub get。每次只改一个场景，不把启用 VM Service 的计时混入墙钟结果。堆测试使用 `--enable-vmservice --no-dds`，让独立的采样器直连本次测试的回环服务，避免多次转发完整的类直方图。

```powershell
# 在新的 PowerShell 中运行，使用当前 Flutter SDK
$env:FLUTTER_ROOT = Split-Path (Split-Path (Get-Command flutter).Source)
$test = 'test/src/cores/div/first_mount/first_mount_test.dart'
$opts = @('test','--no-pub','--no-test-assets','--concurrency=1','-r','expanded')
$env:MOUNT_PAIR = 'leaf'       # leaf / emptyStyle / sized / child / inherited
$env:MOUNT_STAGE = 'frame'     # build / layout / frame
$env:MOUNT_ORDER = 'normal'    # normal / reverse
$env:MOUNT_DEPTH = '0'         # 0..64
$env:MOUNT_N = '128'
$env:MOUNT_HEAP = '0'
flutter @opts $test

$env:MOUNT_HEAP = '1'
$env:MOUNT_N = '64'            # child 建议 32；1 仅用于 leaf 单节点冷路径
flutter @opts --enable-vmservice --no-dds $test
```

在一次性干净副本的仓库根目录，分别对原始文件执行 `git apply --check packages/benchmarks/test/src/cores/div/first_mount/cascade.patch` 或检查 `both.patch`；仅在该副本中用同一命令去掉 `--check` 试验。两个补丁不要叠加。保持编译缓存后再启动单个测试。恢复副本并检查 RenderDiv 与基线一致后再跑全套。注意不要在正式工作树应用这些尚未做功能回归的原型。
