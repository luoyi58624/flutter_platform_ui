# 计算边界和行为验收

> 这是历史提案，保留当时的类名与行号。[审核意见](REVIEW.md)建议暂缓的实例更新、重入、解绑行为均有[独立实例测试](../../../packages/core_widgets/test/src/cores/div/style/engin/instance_test.dart)。当前源码见[迁移对照](migration.md)，验收见[实施记录](README.md)。

[入口与示例](PLAN.md) · [性能预算](budget.md)

本页区分**基线行为**、**需要修复的问题**与**拟定合同**。把现有行为做成对照时，不能把已经证实的错误也锁定为正确答案。

## 1. 先拿反例检查设计

下表前五项在 `7b31313` 的 Windows 无头临时探针中观察，探针只测现有实现，无新引擎可测。应在实施第一步把最小复现和期望写成持久测试。排查时捕获到错误不表示目标断言已经通过。

| 输入序列 | 当前观察 | 处理 |
|---|---|---|
| 父红 → 子显式绿 → 父改蓝 → 同一子移除绿，child 为文本 | 最后是旧红，预期蓝 | **先修复。** 旧版 `propagator` 剪枝跳过了缓存刷新，`RenderDiv` 后续仍用旧的父快照。见[当前继承逻辑](../../../packages/core_widgets/lib/src/cores/div/element/inheritance.dart)。 |
| 同一 ValueListenableBuilder 跨帧依次只读 `Div.of(context).hasTap → isSelected → hasTap`，无 Event，每轮鼠标按下和松开 | 按压需求/派发器为 1/1 → 0/0 → 1/0；首轮读到 true、false，末轮没有反馈 | **先修复。** [DivStateSource](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/state.dart) 以历史并集判断“新增”会漏掉恢复订阅。最后一轮应为 1/1，且只收到一次 true、false。 |
| 同时 hover + selected + dark；hover.selected 声明绿、dark 声明蓝，两个分支都给正文和 onSelection 设色 | 正文绿，选区蓝 | 普通变体按层覆盖；[选区提取](../../../packages/core_widgets/lib/src/cores/selection/core/participant.dart) 目前深度优先。按两套现状保护，统一顺序属于另一个行为变更。 |
| 真的 RenderProxyBox 持有旧 RenderDiv，外有暗色作用域，没有 Div Widget | 基础红，显式 `setDark(true)` 后蓝；2 次级联、1 次布局；无 EventEngin | 当前手工宿主不会自动获得 Element 环境。新路径把已计算的蓝色快照直接交给盒子，期望盒内 0 次级联。 |
| 同一节点一次换 Style、selected、disabled、亮暗和容器宽度到 640，命中 `onDark.onSelected.onDisabled.sm`，再到 641 | 两次更新各 1 次级联，先命中再退出 | 保留批量提交；不能靠多个 setter 顺序执行。 |
| 仅换 textOptions.textBaseline：alphabetic → ideographic | 旧 ResolvedStyle 可相等，实际正文基线不同（前序探针） | 新输出必须区分本地选项。不能用旧快照相等丢弃变化。 |

另对一份 13 个同层宽度 + 3 条嵌套覆盖的声明，枚举 8,192 个原始状态组合，对照独立写出的优先级规则，旧 resolver 的 width 差异为 0。含现实输入不可达的位组合，只验证这份声明的排序，不等于验证全部样式或整个状态机。

**两项修复的约束：**

- 继承剪枝继续保留。优先在已挂载节点**撤销可能遮挡继承的本地声明**时，先按当前逻辑父优先、物理父回退，补读最新的 committed，再算一次。无旧遮挡的普通样式更新不要爬祖先；不在每次父变动时重算所有被挡住的后代。补测部分撤销、变体退出、父动画中、换父、祖先移除、跨 Portal、连续两层遮挡。若采用剪枝点只刷新父引用的方案，也必须证明不会多做级联或下钻。
- 跟踪需求按**当前**读者集合，不按历史位。新增按压立即接入；收缩等同一次 build 的读位合并后再裁定，避免先读 selected 再读 hasTap 时误取消进行中的按压。只在读者确实存在时维护；命令式监听、多个读者、换父、离树也要重新判定。不能把“这一帧没 rebuild”当成退订；框架没有报告读取变化时，保留上次登记，直到新登记或离树。业务 Event 仍在时只关反馈线，不销毁业务入口。

## 2. 最终样式到底包括什么

`Style` 是声明，`ResolvedStyle` 是不可变的语义值。**只扩充已有结果，不增加 StyleResult / RenderStyle / StylePatch 三套模型。** 从一份已解析值和同一份外部环境、内容、约束出发，应产生相同绘制，不必回查原始 Style。

| 数据 | 计算和存放位置 | 特别约束 |
|---|---|---|
| 字号、颜色等文字字段与段落对齐 | 复用现有 textStyle、textAlign | 能借父引用就借。装饰线、文字背景、softWrap、textOverflow、maxLines 五项是本地项，不从父带入。 |
| direction、cursor、pointerEvents、iconSize、iconColor | inheritedBox | 可以继承；光标改变不是整体重新布局。 |
| 宽高、边距、背景、装饰、变换、滤镜等 | box | 不继承。长度保留 Dimension 语义，不能把具体父宽或子尺寸缓存进样式。 |
| 任意对象键的变量 | inheritedVars | 本地与激活变体按顺序覆盖。表等值稳定化，按键分发，字段变化掩码为空也不能丢掉变量变化。 |
| StyleOptions、TextOptions | ResolvedStyle 的可空本地输入；`effectiveTextStyle()` 缺省使用自身选项，显式传入非空选项时优先用传入值，省略或 null 用快照本地值 | 不继承、不做过渡。像素对齐和物理像素开关传递到渲染，DPR、语言、辅助功能、缩放的实际环境仍由宿主提供。保留未启用选项现状。 |
| userSelect、onSelection | 本节点的选择声明与本地两色贡献；颜色可用已有值类型下沉或可空具名 record | 不用选中态 selected 代替文本选区。保留 userSelect 当前按节点查找和选择边界；选区前景/背景按槽分别向祖先回退，不能复制到普通 color/bgColor。 |
| transition、animation、starting，依赖了哪些状态 | 由同一份编译声明提供内部查询给组合方，不随每个静态结果装一份运行时 | 改时序但目标相等也要同步动画配置；无时间概念的一次解析只返回目标，不播放动画。 |

建议读取面为 `value.options`、`value.textOptions`、`value.userSelect`、`value.selectionColor`、`value.selectionBackgroundColor`，不要求用户解包内部缓存。本地项全部缺省不分配额外对象。比较三种成本：内联可空字段对每个快照的留存、一个可空具名 record 在罕见节点的分配、缓存复用。默认先用**一个可空本地槽和类型化 getter**，没有数据时为 null；是否保留取决于实测。同步更新构造、相等、hashCode、copyWith/清空、生成文件和 `fromExisting`；`fromParent` **不复制**该槽。若生成器不支持记录，改用已有字段类型，不再发明一个类。不把 Style 本体、BuildContext、渲染节点、订阅者塞进结果。

**兼容性决策，S2 前单独评审。** `7b31313` 的 `style/options_test.dart:36–39` 明确要求仅 pixelSnap 不同的旧级联结果相等（[现行断言](../../../packages/core_widgets/test/src/cores/div/style/options_test.dart)）。若继续沿用这一点，外部只比较结果就会漏掉重绘。建议让**完整输出**的相等与 hashCode 纳入本地项，而**继承投影**仍相等；作为语义变化记录迁移说明，审计集合键、缓存、生成器和所有相等早退。把原测试拆为“继承组不变、后代没得到本地项、整体结果不同、换值只重绘、非法变体仍报错”，不直接删除测试。若要求旧相等性一字不变，则必须放弃单一 ResolvedStyle 输出或另传本地项，两者不能同时承诺；不推荐靠隐式读取原 Style 绕过去。

**必须迁走的回读**：Div 绘制和 [paint_controller](../../../packages/core_widgets/lib/src/cores/div/render/paint_controller.dart) 的 options、[TextEngine](../../../packages/core_widgets/lib/src/cores/div/text/engine.dart) 与 [Icon](../../../packages/core_widgets/lib/src/cores/icon/element.dart) 的 textOptions、[文本选择](../../../packages/core_widgets/lib/src/cores/div/text/selection.dart) 和选区参与者的 userSelect、[编辑器](../../../packages/core_widgets/lib/src/cores/editable/state.dart) 对祖先选项和过渡覆盖的查询。内容自身的 Widget 声明、选区范围、当前焦点、语义、图片资源、DPR 并不是 Style 计算结果，不混入快照。

## 3. 一份算法，两个环境入口

1. 先验证声明树，编译稀疏字段和变体依赖。未命中的 onDark、onSelection、starting、关键帧也要执行已有配置检查；禁止把 options 或 textOptions 放进变体。保留现有深度保护并补边界测试。共享声明按路径应用，不能用一次全局 visited 去重掉第二条有效路径。
2. Widget 路径只在声明（含嵌套）需要时调用 [ThemeModeProvider.isDark](../../../packages/core_widgets/lib/src/cores/div/style/theme_mode.dart) 和 [BreakpointProvider.matchOf](../../../packages/core_widgets/lib/src/cores/div/style/breakpoint.dart)。无 provider 时沿用 MediaQuery 回退；需要但环境缺失时给出可定位的错误，不默认为亮色或无断点。显式入口用给定亮暗和 BreakpointData.match，无依赖订阅。
3. 父输入只取可继承投影。应用基础声明，再按层应用所有匹配的路径；每条路径的条件必须全部成立。同层顺序为 `xs → sm → md → lg → xl → hover → tap → focusWithin → focus → focusVisible → selected → dark → disabled`。断点是可同时命中的上界，不是单选枚举。嵌套层后写覆盖；“disabled 最后”只对同层成立。
4. 仅非 null 的声明进入字段写入。普通字段按现有 [FieldSpecs](../../../packages/core_widgets/lib/src/cores/div/style/engin/field_spec.dart) 解析。变量是独立通道；局部选项和选区有自己的比较规则。不要在热点上先 merge 一串 Style 再解析。旧 `Style.resolveEnvironment` 继续返回声明，`Style.hasFocusStyle` 保留仅 focus / focusVisible 的判据。
5. 批量更新先收齐新输入，再计算一次。状态变化不命中变体时仍更新事实，但不重算目标；局部字段或父快照变化不能被状态短路挡住。先更新 value 再通知，回调内重入合并为下一轮最新输入，不递归发布中间值；等值回写停止，订阅方不得无限翻转。异常用 finally 解除更新锁；无效声明不得留下半更新状态。

## 4. 谁启动什么

**声明需求 ≠ 当前状态 ≠ 资源是否已启动。** 用现有编译信息回答“可能依赖什么”，组合方汇合当前 Event 能力、读者和平台需求后决定开关。没有状态监听就不创建 DivStateSource，没有录入手势就不创建按压/拖动会话。下表的“打开”仅限组合路径，单独解析永远不启动这些资源。

| 来源 | 组合路径打开 | 不能顺带启动 / 容易踩的边界 |
|---|---|---|
| width / height、bgColor、普通文本 | 实际需要的布局、填色、文本排版 | 没有事件、焦点、状态订阅、动画、变量索引；没有文本不建 TextEngine。字号和无障碍环境由文本宿主按需取得。 |
| selected / disabled | 外部受控位；有对应变体才需要重新算样式 | 不是手势；disabled 不清 selected。切换选中不能创建 EventEngin。 |
| onDark、五档断点 | 只读声明树中出现的维度 | 初次挂载不用主题过渡。环境没变不重算；同一个 context 改主题、容器换宽、换 view 也要生效。 |
| onHover、hasHover 读者 | 现有 MouseTracker 进出、进入时几何和需要的命中 | 纯 hover 不创建 EventEngin。游标、滚动冻结、静止指针下样式切换需刷新命中。 |
| onTap、hasTap 读者 | 按需接现有 `onTapChanged` 的 **pressVisible**，即使没有业务 onTap | 不是原始 Down、物理 pressed 或业务 Tap。保留延迟显示、键盘按压、移出/移回、取消、手势接力。仅按压样式不得虚构业务点击。 |
| onFocus、onFocusVisible、onFocusWithin | [Focus 绑定](../../../packages/core_widgets/lib/src/cores/div/focus/binding.dart) 提供真实主焦点、子树焦点和导航来源 | within 不自动增加遍历落点。现状纯 focus/within 也建派发器；减少分配前须保住祖先焦点事件。 |
| 仅 Event、仅键盘或焦点回调 | EventEngin 独立处理，宿主决定命中和焦点 | 无对应变体时不因事件反复进入解析。替换同形闭包也要转交新回调，不能用样式等值挡住事件更新。 |
| vars、正文和选区读者 | 现有按键、按位、正文和选区登记，按来源通知 | 读一次 `Div.of(context)` 本身不分配订阅源；状态变化即使样式完全没变也可能需要通知读者。 |
| transition、animation、starting | 有实际可播放字段时再建驱动和时钟，沿用 TickerMode | 仅声明未命中、零时长且无 delay、关键帧为空、离树都不能留下跑动时钟。仅声明暗色不启动动画。 |

实测无事件的普通、selected、hover 节点首挂没有派发器；tap、focus、within 和未激活的 `onDisabled.onTap` 都分配了一个。给这七类节点**手工** `setHover(true)` 均做了一次级联，不代表每个节点都会收到真实 hover。目标：组合层先处理状态和读者，**再**按需求位判断是否计算。对嵌套变体至少保留触发它所需的信号，不能只看当前命中叶子；可以先按外层受控位排除不可达分支，必须补测光标静止、按压中途和已持焦时再开启。缺少可靠事实时不伪造半次手势。

**三个具体接线点：**

- [按压](../../../packages/core_widgets/lib/src/cores/div/event/tap/tap.dart)：只在需要反馈时装一个 onTapChanged。EventEngin 负责虚拟按压、延迟与取消；Div 转换成 pressed 位。不靠包装或替换用户的 onTap。纯样式解析不拥有任何输入。
- [焦点与键盘](../../../packages/core_widgets/lib/src/cores/div/event/keyboard/keyboard.dart)：现有通知从当前盒沿 _keyPath 向父级找处理者。优先试验“纯 within 只观察 FocusNode；纯焦点样式在真正获得主焦点、需要向祖先派发时才确保输入入口”。完整送完 blur、清理按键后再按存活需求释放。验证没有改变空白区命中、焦点恢复、冒泡目标及顺序，否则保留已有桥接并标记性能未达标。
- **几何**：局部坐标、内容原点、真实边界测试复用 EventEngin 现有可选回调，由渲染持有者接入。变换、裁剪、圆角、margin、padding、像素平移各应用一次。pointerEvents.none、自身/后代重新允许命中、禁用表面拦截及 translucent 不能简化成同一个 bool。独立输入根和兼容 InputPath 对一次命中只能派发一次。

### 同一轮更新

1. 一次接收新声明、父输入、selected、disabled、环境位、焦点和事件配置。先完成校验，记录需要变更的源。禁用时先使新输入不可进入，用**旧** Event 结清活动分支，清 hover / press，保留 selected；失焦通过真实 FocusNode 路径结算，不能吞掉 blur 或把旧 Up 交给新实例。
2. 被动汇合输入期间，不为每个 setter 单独级联。替换 Event、重新接线和旧反馈释放都可同步回调；先落状态，再核对本轮是否已被替换、摘树或 dispose。尝试撤掉正在使用的按压线时处理旧可见反馈，不能覆盖业务监听或保留旧 pressed。
3. 合并父快照、环境、声明和状态，只做一次目标计算。焦点丢失同步清 visible；可只有 within 而没有 focused；建议公开入口统一处理冲突状态：disabled 时清除并拒收 hover 和按压，重新启用等待新输入；visible 只在 focused 时生效，focused 时同时视作 within。独立样式引擎可计算这些视觉位，但**不能**取消真实手势或请求失焦。手工把两个引擎连起来时，调用者还要单独更新输入禁用和语义。
4. 先写入新样式、有效内容和订阅需求，再在安全阶段通知读者。相同目标如只改时序、订阅或回调，处理对应通道，不伪造像素变化。跨 Overlay、LayoutBuilder、回调内改变父级/卸载用现有 [BuildDependencyPhase](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/build_dependency_phase.dart) 和生命周期检查，避免递归 build。

## 5. 从目标到画面：不要把 auto 解成 335

| 名字 | 归属 | 宽度从 100 切到 auto、自然宽 335、线性 100 ms |
|---|---|---|
| target | StyleEngin 的最终语义值 | 改完即 `box.width == null`，整个过渡不变 |
| committed | 组合方交给 RenderDiv 的本帧快照 | t=0 是 100；t=50 ms 是 217.5；t=100 ms 恢复 null |
| used | RenderDiv 在真实约束下算出的盒尺寸 | 本例宽松约束下为 100 → 217.5 → 335；随后子变宽到 410，无需换样式即可变成 410 |

这组数字来自前序探针，不是任意约束下的承诺。基础宽 100，变体写 null 是“不覆盖”，写 `'auto'` 才是“覆盖为自动”。[Dimension.parse](../../../packages/core_widgets/lib/src/styles/style/dimension.dart) 本身对两者都能得到 null，差异发生在**是否进入写入**。数字、百分比、既有 Dimension、内部 calc、无效输入都要对照旧实现；不能把断点宽度拿来算百分比。

- 普通节点只提交一次。保留 [CascadeTick](../../../packages/core_widgets/lib/src/cores/div/style/internal/cascade/tick.dart) 的差异与采样逻辑，但改为**消费已给出的目标**，不再内部调用 resolver。无动画时 target 与 committed 共用对象。只有真实动画才需要两份值和时钟。直接给 RenderDiv.resolved 两个快照表示两个已决定的帧，不自动补间。
- 原有 [driver](../../../packages/core_widgets/lib/src/cores/div/style/internal/animation/driver.dart) 与 [FieldAnimation](../../../packages/core_widgets/lib/src/cores/div/style/internal/animation/field_animation.dart) 留在组合路径。from:auto 读上一次已布局的盒尺寸（不含 margin）；to:auto 只登记待测轴，在新 child 和约束就绪时由 RenderDiv 一次测量两轴目标，再按 committed 正式布局。只让过渡临时持有测量端点，不回写目标、Style、缓存或 StyleEngin。没有可用尺寸按既有离散回退，不猜成 0。
- 进度相同不等于几何没变。百分比继续使用布局参照；无界轴、min/max、aspectRatio、换向、两轴同时 auto、入场、过渡中改 child/约束、延迟期间反转和中断都要复测。补测前检查活动动画仍是同一代，取消、摘树或换目标后丢弃迟到测量。dry/intrinsic 不写回真实动画状态。
- 时序表随变体整表覆盖，后声明且覆盖字段的 transition 优先，空表和显式零时长有意义。保留关键帧占用优先、同目标继续原时间线、改向从当前样本开始、无变化字段取消旧过渡。主题过渡覆盖本地时序，继承的主题样本不得在每一代重新启动；瞬时主题也要传递防重启动信息。关键帧首帧不能闪回基础值。
- starting 只在首次 attach 且符合既有条件时执行；detach 取消过渡和待测端点，重挂不重复入场，关键帧按现状重建。TickerMode 切换和换父要更新时钟来源。完成回调重入启动新动画时只清理旧实例。

## 6. 接收快照与刷新

- **共同落点**：构造、applyStyle、继承、主题、动画都进入同一个提交实现。内部路径已有可信差异时复用；公开 applyStyle 没有 mask 时从旧 committed 和新快照比较，调用者不提供脏位。先按引用和组短路，再比较变化组。声明稀疏表只描述新声明，不能据此忽略被删除的旧字段。
- **变化分开算**：52 个 TransitionField = 21 文字 + 5 继承盒 + 26 普通盒；其中 21 个可继承，28 个带布局影响，两者有重叠。沿用两个 30 位分段，别与 13 个状态位混在一起。本地选项、选区、变量、动画配置另比较，不能因为 changedMask 为空就全部早退。
- **物理副作用**：沿用 `DamageRouter` 的字段路由（[现行实现](../../../packages/core_widgets/lib/src/cores/div/render/frame.dart)）。尺寸/文字度量触发布局；纯色只绘制；光标和 pointerEvents 更新命中；变换与裁剪同步命中范围、语义与坐标；透明度、滤镜切换检查合成/图层；clipper、图片、描边、像素对齐和 DPR 更新各自处理旧监听及缓存。逻辑继承传播由组合方做，不让解析器标脏。不能用“全量 markNeedsLayout”兜底。
- **首挂不能靠对象身份猜**：当前 tick 用 `identical(oldCommitted, ResolvedStyle.initial)` 判断初次提交。将来共享默认结果前改为明确的首次提交状态，否则空 → 非空会漏标脏。首次合成过滤、已有内容或预装子树、挂载前写值和重挂必须单测，不能仅凭 firstChild 为空跳过后续内容。
- **继承只处理真实边**：组合模式逻辑父优先，缺失时才查物理最近 InheritableNode；穿过普通 RenderBox、Portal、captureAll、GlobalKey 换父、跨 view 时去旧边、建新边，避免双投递。字段、变量和按需选区通知分别传播；嵌套投递不能让另一个根的同字段被误剪枝。独立输入的 RenderDiv 拒收上游自动改写，作为显式边界；若允许在它下方接旧的组合节点，只能从其 committed 向下继承，不得倒灌到自身。
- **手工盒子的环境来源**：不绑 Element 时，physicalPixels 沿用所属 RenderView 的 devicePixelRatio（无视图时比例 1），文字优先显式 textOptions，其次按现有渲染路径读取所属视图可用的语言和缩放。没有 Widget 时无法自动获得局部 MediaQuery、主题或 FocusScope 的覆盖；宿主需在环境变化时更新输入、使相应布局/绘制失效。不能从全局第一个 view 偷取配置。
- **生命周期**：独立模式构造即能读值，离树时赋值只保留最后一份，attach 重新接资源并应用；不注册 Element、Ticker、EventEngin 或样式父订阅。保留文本和矢量图标等无需 Widget 的载荷；Widget、依赖 Element 的 WidgetSpan 和需拆子树的结构交给 DivElement。既有 child 接口不是任意 Widget 或 RenderBox 的收容口。手工子树销毁先解除父子关系；detach 可重挂，dispose 后禁止访问、绑定和迟到回写。

## 7. 可独立验收的测试矩阵

业务行为与计数断言放在 [core_widgets/test/src/cores](../../../packages/core_widgets/test/src/cores/)，墙钟和堆采样放在 [benchmarks](../../../packages/benchmarks/)。示例和第一组黑盒测试只用公共导出；内部结构计数放在另一组。已有测试是起点，不声称覆盖右栏所有新要求。

| 入口 / 起点 | 必须增加或保留的断言 |
|---|---|
| **只用 StyleEngin**（新），[旧公开 API](../../../packages/core_widgets/test/src/cores/div/style/public_api_test.dart) | 不造 RenderBox、不接输入根。手动与 context 对照亮/暗、容器与窗口；同一 context 亮→暗→亮，移除再加变体。setter、批量、更新父值、重入、回调解绑、等值不通知。 |
| **只用 EventEngin**，[公共入口](../../../packages/core_widgets/test/src/cores/div/event/dispatcher_public_api_test.dart)、[真实交互](../../../example/test/src/pages/event_test.dart) | 独立 RenderBox 真实命中、业务 tap 恰一次、拖动接力、键盘激活、取消、detach/reparent/dispose。无 Style 和 Div；重绑同一盒必须失败，旧指针不能唤醒新实例。 |
| **只用 RenderDiv**，[手工宿主](../../../packages/core_widgets/test/src/cores/div/render/render_test.dart) | 用字面量 ResolvedStyle，不导入引擎类、不套 Div。创建→写值→挂接→改字→改色→改宽→换父→离树写值→重挂→释放。记录 size、绘制命令、坐标、hit test、语义、layout 次数和是否残留资源；混用入口须失败。 |
| 单字段与组合，[级联](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/cascade_test.dart)、[选项](../../../packages/core_widgets/test/src/cores/div/style/options_test.dart) | 逐个字段做声明、覆盖、删除、等值、继承或隔离、损伤分类；枚举 13 位排序及 29/30 分段边界。比较的是固定参考值，不让新旧两侧都调用同一个新函数充当正确性证明。 |
| [环境](../../../packages/core_widgets/test/src/cores/div/environment_test.dart)、[主题](../../../packages/core_widgets/test/src/cores/div/theme_mode_test.dart)、[多 view](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/responsive_multiview_test.dart) | 自定义断点等于/跨越上界、多个档同时命中、相同档内改变宽度、无 Provider 的 MediaQuery 回退、作用域嵌套、同帧语言与 DPR 切换。 |
| [禁用](../../../packages/core_widgets/test/src/cores/div/disabled_test.dart)、[焦点](../../../packages/core_widgets/test/src/cores/div/element/focus_visible_test.dart)、[重入](../../../packages/core_widgets/test/src/cores/div/event/dispatch_reentrancy_test.dart) | 抬起前禁用父、替换事件、取消中销毁，hover 不残留，键盘/鼠标焦点环切换；按压视觉早于或晚于真实按键的情形。加减读者不篡改回调和命中。 |
| [订阅清理](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/reader_cleanup_test.dart)、[变量](../../../packages/core_widgets/test/src/cores/div/style/internal/state/vars_dispatch_test.dart)、[选区](../../../packages/core_widgets/test/src/cores/selection/core/on_selection_extract_test.dart) | 遮挡解除与订阅恢复两个反例；缺键→新增→删除、混读状态和变量、父只换变量、Portal/Overlay 关闭、选区两色分别回退、userSelect.none/text/all 嵌套。 |
| [动画](../../../packages/core_widgets/test/src/cores/div/style/internal/animation/)、[布局](../../../packages/core_widgets/test/src/cores/div/render/layout_test.dart)、[损伤](../../../packages/core_widgets/test/src/cores/div/render/frame_test.dart) | 进入/退出样式、帧中重定向、主题继承不重播、auto 双向与内容变化、TickerMode、滤镜和裁剪切换、纯 paint 不 layout；原有手工宿主与 Widget 路径并行对照。 |

公共导出回归还要覆盖 Edit、Icon、Image、输入选区、菜单/浮层、Material 2 水波纹和 Windows 示例中对 RenderDiv 或 DivRenderObserver 的读取。检查所有 `runtimeType ==/!= RenderDiv` 快路径；不能用子类替换全部 Div 节点后无声失去命中矩阵、变量剪枝和鼠标优化。

每阶段先跑最相关单文件，子集每次上限 10 秒，超时不记通过；记录启动信息并按归属处理、复查残留。实施完成涉及底层组件，最后再做分析、全量行为回归和独立的性能验收。规划时的临时用例不代替这些测试。
