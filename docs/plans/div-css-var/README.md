# CSS 自定义属性与 Div.getVar：继承、失效和精确通知

[先行计划](PLAN.md) · [Chrome 探针](../../../packages/benchmarks/test/src/cores/div/get_var/browser/probe.html) · [三次一致的结果](../../../packages/benchmarks/test/src/cores/div/get_var/browser/summary.json) · [Div / Flutter 官方注入基准](../../../packages/benchmarks/test/src/cores/div/get_var/INDEX.md)

**结论：保留 Div 的按键读者索引，下一步先测变量表从父宿主传到子宿主的成本。** 在同一个宿主上，索引已经能把 100 个组件筛成 0、1 或 100 个重建者。它不能让上游的 100 个子宿主免于接收新表。反过来，浏览器共享一张继承表，也不代表它能只找到读过某个变量的元素。这是两种不同的优化。

本轮只研究普通内联声明、继承与计算样式，不修改 Div。仓库基线 `0fe6f91`。浏览器源码链接固定到 Blink `5519a0d`、Gecko `76881a5`、WebKit `68717c4`；**只有 Chrome 159.0.8154.112 做了本地实验**，解释其计数与关键分支时另链对应发布标签。没有 Firefox / Safari 的运行时间、内存或行为排名。

## 1. 先把三种依赖分开

| 关系 | 例子 | 解的问题 |
|---|---|---|
| 同一元素上的求值依赖 | `--alias: var(--base)` | 先算谁？引用缺失或成环怎么办？ |
| 样式对变量的使用 | `background: var(--alias)` | 继承环境变了，能否沿用旧样式或替换结果？ |
| 活跃对象的订阅 | `context` 所属 Element 读 `getVar(k)` | 哪个对象要收到通知，什么时候可以重建，离树怎样释放？ |

在下文核查的三个浏览器的普通继承路径中，**没有看到用全局「变量名 → DOM 读者列表」作为派发主路径**。这不是说它们没有任何按名称的记录。文档注册标志、容器查询涉及的名字、替换缓存以及求值图都能记名字，但用途与存活期不同。用 JavaScript 读一次计算样式，也不会因此登记一个待回调的 JS 消费者。

### CSS 要求的结果，不是指定的数据结构

- 普通未注册自定义属性默认继承，在当前元素上完成变量替换后再向下继承。例如父节点 `--base:red; --alias:var(--base)`，孩子只改 `--base:blue`，继承来的 `--alias` 仍是红色。多一层 `--third:var(--alias)` 也遵循同一规则；要在孩子上跟随新值，须在那里重新声明引用。[CSS Variables：自定义属性与循环](https://www.w3.org/TR/css-variables-1/#cycles)
- 缺失键和直接互相引用的无效变量可触发外层 fallback；`--length:12px` 却是合法令牌。`background-color:var(--length,red)` 替换后类型不合，不会回去选红色，例中得到透明背景。不要把「变量无效」与「目标属性替换后无效」混为一谈。[变量替换](https://www.w3.org/TR/css-variables-1/#using-variables) · [计算值阶段无效](https://www.w3.org/TR/css-variables-1/#invalid-variables)
- 注册属性可设置语法、初始值和 `inherits:false`。这改变默认继承，不是通用的子树隔离开关：显式 `inherit`、由变量算出的可继承 `color`、容器样式查询仍可能影响下层。[CSS Properties and Values API](https://www.w3.org/TR/css-properties-values-api-1/#inherits-descriptor)
- `getComputedStyle` 返回可观察的解析值，读具体属性时可能要求引擎先更新样式。标准不规定必须维护哪种订阅表，也不要求每次写入都立即遍历后代。[CSSOM](https://drafts.csswg.org/cssom/#dom-window-getcomputedstyle)

Div 存的是已提供的 Dart 对象，没有 CSS 令牌替换语义。缺失键也要订阅；类型不匹配通常抛错，读 `double` 时允许 `int` 转换。引入 CSS 的解析器或环检测不会自动优化这种读取。[StyleContext.getVar](../../../packages/core_widgets/lib/src/cores/div/style/context.dart#L34) · [readVariableForBuild](../../../packages/core_widgets/lib/src/cores/div/element/inheritance.dart#L130)

## 2. 用 100 个叶子验证：结果没变，引擎做了多少事？

测试树是 `host → layer → 100 leaves`；`direct` 组省去中间层。host 预置 `--k0` 到 `--k10`，默认只改 `--k0` 从红到蓝。每个使用变量的普通叶子用 **一个渐变声明引用 10 个不同的键**：命中者读 0…9，其余读 1…10。不是 10 个独立 CSS 属性，也不是 1,000 个元素。

| 场景名 | 与默认条件的差异 | Chrome 样式解析计数 | 最终渐变改变的叶子 |
|---|---|---:|---:|
| direct-none | 无中间层，叶子不用变量 | 101 | 0 |
| relay-none | 多一层，叶子仍不用变量 | 2 | 0 |
| relay-unrelated | 都用变量，没人用 k0 | 102 | 0 |
| relay-one | 仅 1 人用 k0 | 102 | 1 |
| relay-all | 100 人都用 k0 | 102 | 100 |
| relay-multi | 全员命中，连续改 k0、k1 | 102 | 100 |
| relay-shield | 中间层把 k0 覆盖为绿色 | 102 | 0 |
| relay-uncover | 独立初始树，只移除绿色覆盖，露出父层红色 | 101 | 100 |
| relay-equal | 红色再写红色 | 无事件 | 0 |
| relay-local | 改注册的非继承颜色，叶子仍取初始黑色 | 1 | 0 |
| relay-revert | 红 → 蓝 → 红，中途不读 | 1 | 0 |
| relay-readback | 同上，中间读取首叶渐变并确认看到了蓝色变化 | 102 + 102 | 0 |

**计数口径。** [Chrome 159 的 Document](https://github.com/chromium/chromium/blob/159.0.8154.112/third_party/blink/renderer/core/dom/document.cc#L2824-L2878) 在每次 `UpdateLayoutTree` 前后对 `StyleForElementCount` 取差，记录为 `args.elementCount`。[StyleResolver](https://github.com/chromium/chromium/blob/159.0.8154.112/third_party/blink/renderer/core/css/resolver/style_resolver.cc#L1419-L1500) 在解析路径计数，可能包含伪元素；继承快路径可以不经过此处。表中数字不是唯一节点数、访问节点数、全量选择器匹配次数、布局次数或耗时。加号表示两个独立事件。窗口内未捕获 `Layout` / `Paint`，不表示后续一帧没有绘制。

**三个能指导 Div 设计的观察：**

1. **没用任何变量 ≠ 只用了别的变量。** 多一层时，解析计数从 2 到 102，但最终背景都没变。即使在计数为 2 的组，首个叶子读出的 `--k0` 已经是蓝色。能跳过解析，不等于不访问节点，更不等于可以保留旧的继承环境。
2. **覆盖保证的是值，不保证整棵子树零工作。** 绿色确实挡住了红变蓝，但本例仍计 102。汇总 trace 无法单独定位触发保守处理的具体分支；不据此断言 Blink 永不剪枝。移除覆盖是另一棵新树上的独立测试。
3. **能否合并取决于中间值是否可见。** 两次写入最后都是红色，插入一次同步读就从 1 变成两次 102。不能因此说读一次要付出 204 倍耗时，也不能把 Div 已经对读者可见的提交推迟到帧尾。

对照仓库[既有分组数据](../../../packages/benchmarks/test/src/cores/div/get_var/index_results.jsonl)中 `impl=index, n=100, group=matrix` 的正反序两轮：未读键、稀疏、一键全员、十键全员对应 **0 / 1 / 100 / 100 次读者 build**。它测的是共享一个宿主时的 Flutter 构建次数，不是 Chrome 的解析计数；多键组的改键数也不同。两组可用来判断筛选发生在哪一层，不能相除得出速度比。

## 3. Blink：从 setProperty 到子树样式更新

### 3.1 写入、标脏、刷新是三个阶段

1. [SetPropertyInternal](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/abstract_property_set_css_style_declaration.cc#L271-L310) 对自定义属性调用 `ParseAndSetCustomProperty`，解析失败或声明无变化走无变更分支。实际修改经 [DidMutate](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/inline_css_style_declaration.cc#L36-L57) 到 [InvalidateStyleAttribute](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/dom/element.cc#L13958-L13972)，标记当前元素，并处理依赖 style 属性的选择器失效。
2. [SetNeedsStyleRecalc](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/dom/node.cc#L1839-L1867) 提升脏等级；本来干净才需向上[标记祖先](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/dom/node.cc#L1707-L1763)，再由 [StyleEngine](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/style_engine.cc#L4683-L4710) 维护重算根。它不是每写一个变量就同步给每个叶子发一条通知。
3. [Document](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/dom/document.cc#L2672-L2696) 在满足生命周期条件时请求视觉更新。读取[计算属性](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/css_computed_style_declaration.cc#L309-L359)则可以提前刷新样式树，依赖布局的值还可能触发布局。不要把“读 CSS”一概算成强制布局。

### 3.2 先求值再共享，不按变量名派发 Element

[ResolveVarInto](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/resolver/style_cascade.cc#L1851-L1885) 查引用、检查环、按需应用被引用的声明、取替换数据，最后处理 fallback。[MarkIsReferenced](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/resolver/style_cascade.cc#L3315-L3329) 对注册属性在文档注册表记引用状态，用于动画合成资格判断；相邻的 `MarkHasVariableReference` 给样式设标志。这两个都不是读者集合。[CustomProperty](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/properties/longhands/custom_property.cc#L107-L215) 区分可供替换的数据与注册类型计算值。

[StyleVariables](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/style/style_variables.h#L28-L67) 用 16 路数组映射树（AMT）。复制时共享根；写共享节点才复制路径，独占节点可以就地更新。整体哈希先排除可能不同的表；通过初筛后仍比较内容，相等再[统一根引用](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/style/style_variables.cc#L11-L41)。这减少的是多层样式保存相同值的重复空间，不是把 1,000 条 Flutter 订阅编码成一棵树。该实现也不提供一般意义的删除，不能原样替换 Dart Map。

### 3.3 为什么多一个空层，计数能从 101 降到 2？

- 先看**当前节点的旧样式**，不是先找叶子读了哪个键。在没有更强差异时，[ComputeDifference](https://github.com/chromium/chromium/blob/159.0.8154.112/third_party/blink/renderer/core/style/computed_style.cc#L487-L503) 发现继承变量表变了，原来有声明或引用则为 `kInherited`；两者都没有才有机会为 `kIndependentInherited`。
- [差异翻译](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/dom/element.cc#L6006-L6024)分别要求下一层按 `kRecalcChildren` 或 `kIndependentInherit` 处理。[ForChildren](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/style_recalc_change.h#L94-L119) 不会无条件把前者一路传给所有孙节点。host 旧样式已有声明，直接孩子走普通重算；无声明、无引用的中间层重算后，可把更便宜的继承机会传给叶子。
- [Chrome 159 的叶子快路径](https://github.com/chromium/chromium/blob/159.0.8154.112/third_party/blink/renderer/core/dom/element.cc#L5810-L5831)拒绝任何变量声明或引用；成功时可以复用旧样式并传播继承数据，失败才回到[常规解析](https://github.com/chromium/chromium/blob/159.0.8154.112/third_party/blink/renderer/core/dom/element.cc#L5957-L5981)。这能解释无引用和引用无关键的差别，不需要假设存在精确订阅表。
- [Blink 研究快照](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/dom/element.cc#L5927-L5995)已放宽：有变量引用时还会看父与自身的继承表是否相等；有声明、动画、自身已脏等仍可能阻止快路径。[不含引用或声明时复制父表](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/style/computed_style.cc#L3311-L3324)；[上游回归测试](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/style_engine_test.cc#L6249-L6276)区分只改 inert 与改变量。不能把快照视为本机二进制。

即使进入常规解析，[匹配属性缓存](https://github.com/chromium/chromium/blob/5519a0d46306a0ad1e01d95becfe728e74bea920/third_party/blink/renderer/core/css/resolver/matched_properties_cache.cc#L190-L204)仍可检查包括变量在内的父继承环境，看能否复用。**缓存命中、继承快路径、根本不进入子树**是三种不同的节省。

## 4. Gecko / Stylo 和 WebKit 的不同选择

### Gecko：复用已匹配规则，必要时只重新级联

- **调度。** [RestyleManager](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/layout/style/RestyleManager.cpp#L3738-L3800) 为内联修改设置 `RESTYLE_STYLE_ATTRIBUTE` 等提示；[Element](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/dom/base/Element.cpp#L6609-L6717) 结合已有脏位和重算根合并范围，[ServoStyleSet](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/layout/style/ServoStyleSet.cpp#L808-L850) 从选定的根进入遍历。读取值时 [nsComputedDOMStyle](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/layout/style/nsComputedDOMStyle.cpp#L1045-L1059) 分别判断样式和布局是否需要刷新。
- **共享。** [CustomPropertiesMap](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/custom_properties_map.rs#L14-L50) 是引用计数共享的当前层加父层，能用空项屏蔽上层值。[插入时](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/custom_properties_map.rs#L161-L232)独占则直接改；共享时同值跳过，小层写时复制，当前层超过 8 项且已有祖先少于 4 层才延长链。[完成级联](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/properties/cascade.rs#L2068-L2125)还会把等值表换回继承表或初始表。
- **传播。** [差异判定](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/gecko/restyle_damage.rs#L59-L78)区分继承与非继承表。继承变量有差异就不能只按非继承属性处理；[子节点提示](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/matching.rs#L798-L834)包含 `RECASCADE_SELF`，样式查询另有范围条件。[CascadeOnly](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/traversal.rs#L615-L645) 能沿用已匹配规则输入，省掉的是重新匹配，不是继承计算本身。
- **环检测。** [substitute_all](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/properties/cascade.rs#L2113-L2125) 使用 Tarjan 的变体处理求值依赖；该快照在[实际需要时追踪 fallback](https://github.com/mozilla-firefox/firefox/blob/76881a5ec75f46263b00a2feb9d2d513c922b342/servo/components/style/properties/cascade.rs#L2269-L2284)。这是当前元素的求值图，不是常驻的 DOM 订阅图。规范文本与实现仍在演进，本实验只断言直接互引，不推断未使用回退分支的跨浏览器行为。

### WebKit：短链继承，按实际引用验证复杂表达式

- **调度。** [Node::invalidateStyle](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/dom/Node.cpp#L1023-L1040) 调整有效性并在需要时向上传递；[Document](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/dom/Document.cpp#L2717-L2728) 已有待执行的单次定时器时不会反复启动。[StyleExtractor](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/StyleExtractor.cpp#L187-L211) 读取属性时可以先补做样式更新。
- **共享。** [CustomPropertyData](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/computed/data/StyleCustomPropertyData.cpp#L35-L129) 优先共享非空根层；非根层才按大于 8 项、祖先少于 4 层决定是否延长链，否则复制当前层并沿用更早的父层。相同父指针能简化比较。[ComputedStyleBase](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/computed/StyleComputedStyleBase.cpp#L117-L170) 分开存继承与非继承数据，同值不写，等值可去重。它和 Gecko 的阈值相似，根层策略并不完全相同。
- **求值。** [StyleBuilder](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/StyleBuilder.cpp#L242-L319) 处理已应用与正在求值的属性。[SubstitutionResolver](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/StyleSubstitutionResolver.cpp#L1398-L1439) 对复杂、只依赖 `var()` 的替换，可保存实际使用的名字、值和结果；下次逐个验证再复用。简单引用本来只需一次查找，调用上下文也可能改变解析，所以这些情况绕开缓存。**这是表达式找输入，不是输入找元素。**
- **传播。** [继承数据比较](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/computed/data/StyleInheritedRareData.cpp#L387-L395)包含自定义属性。[TreeResolver](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/StyleTreeResolver.cpp#L325-L357) 对普通继承变化通常看直接孩子；若样式容器查询用到的名称发生变化，可能扩大到整棵子树。普通 `Inherited` 变化不符合[快速继承](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/StyleTreeResolver.cpp#L1353-L1374)条件，但常规路径仍可利用[匹配声明缓存](https://github.com/WebKit/WebKit/blob/68717c460405b4499a2c9317aa4be7b2ded8bb80/Source/WebCore/style/MatchedDeclarationsCache.cpp#L141-L184)。

| 机制 | Blink | Gecko / Stylo | WebKit | Div 当前实现 |
|---|---|---|---|---|
| 继承值共享 | 16 路树，写时复制路径 | 有界父链，写时复制 | 非空根共享，短链或复制 | 空声明借表，必要时合并 Map |
| 缩小下一步工作 | 旧样式标志、表比较、独立继承 | 差异提示、只重做级联 | 继承类别、替换与声明缓存 | 宿主等值截断，读者按键命中 |
| 合并工作 | 标脏根、等刷新或同步读 | 重算根、遍历提示 | 有效性、文档定时器 | 宿主同步提交；命中后决定立即或延期 |
| 不宜误读为订阅的东西 | 注册属性被引用标志 | 引用图的强连通分量 | 表达式替换缓存 | Flutter scope 负责生命周期，不负责按键筛选 |

## 5. 对照 Div：哪些工作 1,000 次，哪些只做一次？

`100 × 10` 的结论要求说明树形。**100 个读者共用一个宿主**和**100 个宿主各带一个读者**完全不同。

### 读取与订阅

[StyleContext](../../../packages/core_widgets/lib/src/cores/div/style/context.dart#L34) 每次 `getVar` 都通过 [StyleDependencyScope](../../../packages/core_widgets/lib/src/cores/div/style/internal/dependency_scope.dart#L22) 查最近宿主，不是每次遍历祖先。复用 `Div.of(context)` 返回对象也不会缓存宿主。每个新读者首次接到这个源时，另外登记 Flutter 生命周期关系，用于离树清理。[VarsBuildDependents](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/vars_dependents.dart#L32) 单人直存，第二人出现才升级索引。

在一个共享宿主里，首轮 1,000 次读取仍有 1,000 个逻辑关系，但只需 100 个读者槽、10 个[键桶](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/var_bucket.dart)、一个[索引](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/var_index.dart#L36)。连续 100 槽的稠密位图有效数据是 `10 × ceil(100/32) × 4 = 160 B`；**不含**对象、Map、反向掩码、生命周期登记等。既有 [heapMatrix](../../../packages/benchmarks/test/src/cores/div/get_var/INDEX.md) 的 100 × 10 组 GC 后 Dart 堆差约 **40.2 KiB**，不是 160 B，也不是浏览器内存数据。

### 提交与派发

以下顺序对应基线 `0fe6f91`。现行 [DivElement._commit](../../../packages/core_widgets/lib/src/cores/div/element/style.dart#L167) 已改为先通知本地变量读者，再向子节点传播。

1. **先传给子宿主。** 基线的 `RenderDiv._commitResolved` 先提交新样式。表非同一对象且内容不等，才向最近可继承子宿主传播；之后才通知本地变量读者。即使本地没有读者，也可能需要更新子宿主，供后代或稍后首次读取。
2. **有效值相同才能停。** 基线的 `reresolveVarsFromInheritance` 先更新父引用，无变量变体时合并后比较；有变体则回完整解析（现见 [DivElement._inherit](../../../packages/core_widgets/lib/src/cores/div/element/inheritance.dart#L68)）。[InheritedVars.merge](../../../packages/core_widgets/lib/src/cores/div/style/engin/inherited_vars.dart#L49) 对空声明和已包含的等值声明借用原表；真正合并时可能复制基表，并通过 `ElMergeModel.mergeValue` 合并对象。不能把所有本地同名键当成完全覆盖，也不能因当前等值而丢掉将来可能生效的本地声明。
3. **再按键筛人。** [notify](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/var_index.dart#L146) 比较该宿主的活跃键，最多扫一轮，遇到变化键覆盖全员可早停。单桶直接收集，多桶按位并集合并，命中快照与派发分离。无人读 k0、大家都读 k1…10 时是至多 10 次键比较，而不是 1,000 次；混合两套键时并集是 11。它仍然不是只读一个变化键，更没有免除上游合并。
4. **决定何时通知。** [BuildDependencyPhase](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/build_dependency_phase.dart#L24) 只在 `persistentCallbacks` 期间检查来源和深度，必要时沿**物理 Element 祖先**验证后代关系。Portal 的逻辑继承路径不能代替该检查。全员命中、无挂起且都安全可整批清桶后标脏；否则逐人处理，已通过整批预检的前缀可能再检查一次。
5. **延期只付给不安全的读者。** [派发与刷新](../../../packages/core_widgets/lib/src/cores/div/style/internal/state/vars_dependents.dart#L102) 对每个源的同一批挂起请求只安排一次帧后回调，并请求一帧；不是每个键一个回调，也不是每个源多出一个显示帧。按 Element 保存首次旧值，补读只加缺失的基线，真正通知前才清本源足迹。多个来源仍可能分别派发，不能用最终 build 数替代标脏次数。

**为什么不能只保留每帧首尾两张表？** 甲读 A，A → B 时需要延期；乙在 B 时首次读，再发生 B → A。刷新时，甲无需重建且要保留订阅，乙必须收到更新。只比较整批首尾会漏掉乙。立即路径已经发出的标脏也不能靠末值自动撤销。[派发回归测试](../../../packages/core_widgets/test/src/cores/div/style/internal/state/vars_dispatch_test.dart) · [树上回归测试](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/vars_index_test.dart)

如果 100 个读者分布在 100 个子宿主，通常走 100 份单读者逻辑，不共享那 10 个桶。总成本要把**访问宿主、合并和比较有效表、各宿主活跃键比较、命中者调度、最终重建**分开累加。仅看 build 为 0 无法确定瓶颈在哪。

## 6. 迁移方案：先确定成本，再决定改动

下面是待验证的方案，不是本轮已实现的提速。

| 顺序 | 建议与进入条件 | 必须同时记录或保证 |
|---|---|---|
| P0 | 先做无行为变化的计数。固定 100 × 10，分别测单源、100 个子宿主、深链、同名覆盖、变体、混合跨域 | 访问宿主数、有效变化数、复制条目、比较键数、命中槽、祖先步数、mark 次数、挂起人数与回调数、build、延迟帧数 |
| P1 | 若大量全命中在最后几人预检失败，验证同一轮能否复用安全判断；若读侧占主导，测一次定位宿主的批量读取 | 不跨提交缓存祖先关系；不能跨 GlobalKey 换父、回调或新 build 复用失效宿主。对照立即、全延期和混合路径 |
| P2 | 若宽表复制显著，先试 Gecko / WebKit 式「共享基表 + 小覆盖层 + 有界压平」，小表保留现状 | 以 Dart 的读写比例确定阈值，不照搬 8 / 4。测随机读、枚举、Map 等价、合并对象、移除覆盖、旧表被长链保留的成本 |
| P2 | 若活跃键扫描占主导，只在上游**已有完整变化信息**时传递候选键，经本层合并后再按类型比较有效值；未知则回退全量 | 不能先扫描整表生成差量再宣称只花变化键成本。处理新增、删除、缺失、`int` / `double`、变体切换和中途新增读者 |
| P3 | 只有很多源同时延期且调度开销可观，才评估共享帧后队列 | 保留每源每读者的基线、顺序、离树校验与重入隔离；不强制延后安全的同帧更新，不拿少一次回调换一帧延迟 |

验证放在 `packages/benchmarks`。先用[现有按键派发测试](../../../packages/core_widgets/test/src/cores/div/style/internal/state/vars_dispatch_test.dart)对照逐次命中和标脏，再分开跑同步提交、实际测试帧、临时分配及 GC 后堆差。加入 1,000 / 5,000 人和 10 / 100 / 1,000 键组，区分挂载、稳定更新、换父和移除。除均值外看 P50 / P95 与最坏延迟帧；正确性不变且主要负载有可复现收益才考虑替换现有路径。

**暂不建议**改成一张全局 DOM 式读者表、把所有变化都积到帧尾、用单个“用过变量”标志替代按键索引，或直接移植 Blink 的树结构。浏览器最有价值的启示是：分别优化“更新了哪些继承环境”和“谁真的要重新执行”，而不是让这两件事共用一个粗粒度开关。

## 7. 复现 Chrome 诊断

[离线页面](../../../packages/benchmarks/test/src/cores/div/get_var/browser/probe.html) · [PowerShell 7 解析器](../../../packages/benchmarks/test/src/cores/div/get_var/browser/read_trace.ps1) · [机器可读结果](../../../packages/benchmarks/test/src/cores/div/get_var/browser/summary.json)。不属于默认 `flutter test`，不依赖 Chrome 扩展或第三方包。

每个场景新建树，先读取全部背景完成预热，标记开始，执行写入，窗口末尾强制读取首叶的目标自定义属性，标记结束；再在窗口外逐个比较 100 个渐变。仅 readback 在两次写入之间额外读一次渐变。页面还验证继承别名、缺失回退、直接循环回退和目标类型不合四个结果。断言失败不会产出完整结果。

正式数据来自 Windows x64 上三次独立启动，复用同一隔离配置，每次均在 10 秒内结束。只比较事件和结果，未对启动时间、微秒耗时、堆或 FPS 做统计。早期未限制 trace 时长的试跑不计入。解析器按同进程、同线程、成对时间标记筛选完整事件，不把不同版本的未知字段当作零次。不同浏览器版本请重新核对计数器含义，不把这一组数字设成跨版本门槛。

在仓库根目录用 PowerShell 7 执行。每次复现使用全新临时目录；保留原始数据供本地检查，不上传含设备信息的 trace 或浏览器配置。以下示例跑一轮。

```powershell
$ErrorActionPreference = 'Stop'
$src = Resolve-Path 'packages/benchmarks/test/src/cores/div/get_var/browser'
$work = New-Item -ItemType Directory -Path (Join-Path 'D:\.temp' ([guid]::NewGuid().ToString('N')))
$chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
$flags = @(
    '--headless', '--disable-default-apps', '--trace-startup-duration=1',
    '--no-first-run', '--no-default-browser-check', '--disable-background-networking',
    '--disable-sync', '--disable-extensions', '--disable-component-update',
    "--user-data-dir=$work\profile", '--trace-startup=blink.user_timing,devtools.timeline',
    '--trace-startup-format=json', "--trace-startup-file=$work\trace.json",
    '--dump-dom', ([uri](Join-Path $src 'probe.html')).AbsoluteUri
)
$p = Start-Process -FilePath $chrome -ArgumentList $flags -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput "$work\dom.txt" -RedirectStandardError "$work\err.txt"
Get-CimInstance Win32_Process -Filter "ProcessId=$($p.Id)" |
    Select-Object ProcessId, CreationDate, CommandLine
if (!$p.WaitForExit(10000)) { throw "超时，不计入结果；请检查本轮进程和目录 $work" }
if ($p.ExitCode -ne 0) { throw "Chrome 执行失败，检查 $work\err.txt" }
& "$src\read_trace.ps1" -TracePath "$work\trace.json" -DomPath "$work\dom.txt" |
    ConvertTo-Json -Depth 5
```
