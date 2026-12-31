# 从 Style 到 ResolvedStyle，再到 Div

**读引擎，从 [index.dart](index.dart) 的第一条导出进入 [StyleEngin.evaluate](engin/engin.dart)。** 如果只想知道一份 `Style` 最终算出了什么，读到 `ResolvedStyle` 就够了，不必跟进 Div。

- **`engin/`：计算目标样式。** 简单宽高和底色看下方第 3 步。需要合并的声明走 [StyleSpec._read](engin/spec.dart) 读取声明 → [write](engin/field_spec.dart) 写入命中字段 → [ResolvedStyleBuilder.build](engin/builder.dart) 生成结果。[字段掩码](engin/bit_mask.dart)和[继承变量快照](engin/inherited_vars.dart)也在这里。可直接看[独立使用示例](engin/README.md)。
- **`internal/`：按需使用的动画算法与订阅。** [CascadeTick](internal/cascade/tick.dart) 根据目标与当前帧决定哪些字段过渡，[状态源](internal/state/state.dart)和[离树退订](internal/state/build_lifetime.dart)管理读者。引擎不依赖这一层。
- **组合路径在 [element/](../element/README.md)**。这里的代码不会自己监听手势、走渲染树或为每个盒子启动计时器。
- **根目录：公开入口和环境。** [StyleContext](context.dart) 由 [Div 入口](../index.dart) 导出，通过 `Div.of(context)` 读取视图状态；[样式入口](index.dart) 导出独立引擎、[明暗主题](theme_mode.dart)和[断点](breakpoint.dart)。

## 从一行声明开始下断点

```dart
const bar = Div(style: .new(width: 48, height: 8, bgColor: .new(0xff0066cc)));
```

1. [`DivElement.createBox`](../element/style.dart)（包内扩展）已经有上下文，还没有 RenderBox。在 `_evaluate` 看输入：本层声明、状态位、父级当前帧。
2. [`StyleEngin.evaluate`](engin/engin.dart) 判定是否能直接读取声明。这里没有交互、环境或动画，不创建常驻引擎。独立求值也会到这里。
3. 看 [`StyleSpec._readDefaults`](engin/spec.dart)：在默认继承下只写宽高和底色，每次求值直接创建不可变盒，不建稀疏表或可变缓冲。换成 `onSelected: .new(width: 'auto')`，再看 [`field.write`](engin/field_spec.dart) 怎样覆盖基础宽度。
4. [`RenderDiv.resolved` → `performLayout`](../render/render.dart)：首帧直接传给构造器。`_layoutSimpleLeaf` 在约束允许时得到 48 × 8。若父级只允许 40，真实宽度变为 40，样式目标仍是 48。

再只换背景色，看 [`_commit`](../element/style.dart) → [`FieldSpecs.diff`](engin/field_spec.dart) → [`commitFrame`](../render/frame.dart)。背景色只触发重绘；宽度变化才要求布局。手工 `applyStyle` 直接从快照差异进入同一条渲染路径，不做前 3 步。

## 什么时候看哪一层

| 想问的问题 | 代码 | 观察值 |
| --- | --- | --- |
| 为什么选择了这个变体？ | [输入](../element/input.dart) → [`_flushInputs`](../element/style.dart) | 状态改变但匹配路径不变时，可以只通知读者。 |
| 最终目标是什么？ | [`StyleEngin.evaluate`](engin/engin.dart) | `DivElement.targetStyle`，不是实际像素尺寸。 |
| 现在画什么？ | [`_Timeline.initial / resolve`](../element/timeline.dart) | `currentStyle`。静态节点与目标共享对象；入场和关键帧先采样，再创建盒子。 |
| 下一个采样点如何生成？ | [时间线](../element/timeline.dart) → [`writeFieldsFromAnimation`](internal/cascade/tick.dart) | 时钟只写变化的字段，不重新解析声明。 |
| 改动传给谁？ | [`_commit`](../element/style.dart) → [`_inherit`](../element/inheritance.dart) | 渲染盒只标记本地失效；逻辑边把实际变化传给后代。 |

## 多条声明同时命中，哪条生效？

- [DivState](../../../styles/style/variants.dart) 的位表示条件，[FieldMask](engin/bit_mask.dart) 的两段 30 位按 `TransitionField` 下标表示属性。不要把两套下标混用。`StyleSpec.of` 通过 `Expando` 按声明身份复用字段表，`declaredMask` 在首次读取时生成；不要原地修改声明和嵌套集合。
- `StyleVariants._scan` 按层展开变体。先应用基础声明，再应用路径上所有条件都满足的分支，即 `(stateBits & conditions) == conditions`。同一字段后写覆盖先写，深层晚于浅层。同层先看父分支顺序，再看 `_priority`。
- **同级从低到高**：`xs → sm → md → lg → xl → onHover → onTap → onFocusWithin → onFocus → onFocusVisible → onSelected → onDark → onDisabled`。例如同时命中时，二级的 `onSelected.onDark` 可以盖掉一级的 `onDisabled`。禁用会抑制悬停和按压。声明树引用明暗或[断点](breakpoint.dart)时订阅对应环境，嵌套引用也算；跨入局部主题时还需为继承的变量选表。多个断点可以一起命中。
- **不能按普通字段覆盖的声明**：`transition` 和 `animation` 各取最后一个不为 null 的列表，`[]` 表示清除。一个字段被多个过渡覆盖时取最后一个。`vars` 按键合并。`onSelection`、`starting` 各有独立处理。`StyleVariants` 扫描路径时同时校验变体、断点、选区、入场和关键帧中不能配置 `options` 和 `textOptions`，包括未激活的嵌套层。

## 什么可以继承，什么只在本层生效？

[ResolvedStyle](../../../styles/style/resolved.dart) 不可变。`ResolvedStyleBuilder.fromParent` 创建子节点的结果，`fromExisting` 则在已有帧上改动。每组第一次写入时才分配缓冲区，结果相等时保留原引用。`CascadeTick` 跳过相同引用的字段组。无动画的首次提交可以跳过本来就要做的布局和绘制标记，但不能漏掉滤镜的合成标记和必要的继承变化。

| 分组 | 从哪里取值 |
| --- | --- |
| `box` | 本层初值。包括尺寸、间距、装饰、裁剪、透明度、变换和滤镜。 |
| `inheritedBox` | 继承父级的方向、光标、指针事件、图标尺寸和图标颜色。 |
| `textStyle`、`textAlign` | 共享父级的 Flutter `TextStyle`，另行继承段落对齐。 |
| 局部文本字段 | `softWrap`、`textOverflow`、`maxLines`、`textDecorationLine`、`textBackgroundColor` 从 null 开始，不用先从父级文本样式中剥离。 |
| `local` | 本层渲染选项、文本选项、`userSelect` 和选区颜色参与完整相等比较，不参与继承值比较。 |
| [vars](engin/inherited_vars.dart) | `ThemeVars` 继承两份 `InheritedVars`，按优先级逐层合并。含 onDark 的路径只写暗表；其他命中路径写两表。每表独立合并模型并稳定引用，动画只改当前样式字段。 |

[Dimension.parse](../../../styles/style/dimension.dart) 接受数字、数字字符串、百分比和已有尺寸。`'auto'` 及非法值会得到 null。动画内部可以插出像素和比例混合的尺寸，但不支持直接传 `calc(...)` 字符串。百分比和混合尺寸要到布局时才有有限的参照值。构建器会清除负的宽、高、行高和非正的最大行数。

## 目标变了，哪一帧开始显示？

- **过渡**：[StyleAnimationDriver](internal/animation/driver.dart) 为每个活动字段跟踪一份 [FieldAnimation](internal/animation/field_animation.dart)。当前值等于目标则取消残留过渡。终点不变时沿用原进度，改终点时从已提交值重新开始。离散字段立即生效。普通过渡时长和延时都为零时同步提交；时长为零仍要遵守非零延时。
- **入场与自动尺寸**：[initial](../element/timeline.dart) 将合格的 `starting` 声明与关键帧合成第一帧，保留节点换父不重播。离开 auto 使用上一次布局的真实盒尺寸；如果是首挂，则取第一帧实际尺寸。向 auto 过渡时才请求[新的内容测量](../render/README.md#geometry-and-layout)，不会把测量值写回声明或目标。
- **主题**：强制主题过渡使用指定时长、曲线和零延时。`inheritedThemeAnimationMask` 中的字段已经是父级这一帧的采样，直接提交并取消本地对应过渡，否则越深的后代越滞后。
- **关键帧**：[KeyframeRunner](internal/animation/keyframe_runner.dart) 按列表位置匹配轨道。帧相同但计时变化时保留进度，帧变化时重建。缺失端点取目标值，重叠字段以后面的轨道为准。首次提交前就要采样，包括撤下轨道后恢复原值。只有本帧实际贡献的字段才抑制本地过渡；延时期间没有向后填充时仍显示基础值。
- **时钟**：过渡和关键帧各有 [AnimationClock](internal/animation/frame_clock.dart)，共用一份 TickerMode 订阅。第一个时钟启动时订阅，最后一个停止时释放。

## 哪些变化要重新布局或传给后代？

1. [TransitionField](../../../styles/style/transition.dart) 标明继承、布局和绘制；[FieldSpecs](engin/field_spec.dart) 计算差异，动画已有的字段差异直接复用。
2. [commitFrame](../render/frame.dart) 安装当前帧并处理布局、绘制、语义、命中与合成。`local` 的变化不一定有过渡字段，不能一看到空掩码就返回。
3. [`_inherit`](../element/inheritance.dart) 排除被本层遮挡的字段，不缓存旧的父快照。父红、子绿，父改蓝时子不必重画；撤下绿色时直接读到父亲最新的蓝色。单独插入的 RenderDiv 不加入逻辑树。
4. 只变变量且没有变体变量时，仅替换变量组。字段、变量和主题一起变时，每个直接子节点至多完整求值一次，只继续传递实际变化。回调发起的新提交单独处理，不用全局位图或帧内去重把它挡住。

[InheritedVars](engin/inherited_vars.dart) 假定键、值和声明都不可变。大表只覆盖少数键时，复用规范化的基础表，已合并值存在单层只读覆盖表中；覆盖较多则转成平表。比较兄弟节点时可以复用基础表的差异，仍须检查各自的覆盖表。提交时只有同一输入快照才可复用先前的相等性判断，不能因此改变订阅和重建时机。

## 谁订阅，什么时候重建？

[Div.of(context)](../div.dart) 定位一次最近的 Div，返回的 [StyleContext](context.dart) 按实际读取的内容订阅。[DivElement](../element/inheritance.dart) 直接维护父子关系。普通读者首次订阅时才向共享的 [BuildLifetime](internal/state/build_lifetime.dart) 登记离树回调。这个节点不提供宿主，也不传递样式。

| 读取 | 订阅行为 |
| --- | --- |
| `element` | 返回逻辑节点，不订阅。`node.styleChanges` 监听当前帧，交互监听单独注册。 |
| 状态属性 | [DivStateSource](internal/state/state.dart) 为每个读者合并同一帧读取的位。后续帧第一次读取时重置，只有变化位与订阅位相交才通知。 |
| `getVar<T>(key, brightness: …, reverse: …)` | [VarsBuildDependents](internal/state/vars_dependents.dart) 按键与选表方式登记，缺失或类型不匹配也记录。新旧快照分别选表比值；多个读者通过[共享索引](internal/state/var_index.dart)合并变化的[键桶](internal/state/var_bucket.dart)。延后通知的读者保留原始基准值，只在因来源变化而重建前清除键。 |
| `textStyle` | `effectiveTextStyle` 把继承文字与本层装饰线、背景色和 `textOptions` 合并。段落对齐独立处理。 |
| `selectionStyle` | 沿逻辑祖先分别找前景和背景，订阅查找时访问的宿主。 |

[BuildDependencyPhase](internal/state/build_dependency_phase.dart) 记录更新来源。`persistentCallbacks` 期间只允许立即标记该来源在 Element 树中的后代，不能立即标记的读者延后到帧末通知。

## 要加字段或排查问题，先看哪些测试？

- 新增字段：核对公开声明及生成方法、枚举容量（0–59）、[声明提取](engin/spec.dart)、[读写与插值](engin/field_spec.dart)、快照分组、构建器和继承重置规则。接上真正的使用方并验证刷新标记。调试计数见 [BenchmarkProbe](../../../foundation/benchmark_probe.dart)。
- 字段和单位：[style_test.dart](../../../../../test/src/cores/div/style/style_test.dart)、[长度](../../../../../test/src/styles/style/dimension_test.dart)、[刷新](../../../../../test/src/cores/div/render/frame.dart)、[公开入口](../../../../../test/src/cores/div/style/public_api.dart)。
- 状态与传播：[优先级](../../../../../test/src/cores/div/style/internal/cascade/cascade_test.dart)、[同批提交](../../../../../test/src/cores/div/style/internal/cascade/commit.dart)、[子树遍历](../../../../../test/src/cores/div/element/inheritance.dart)、[变量收集](../../../../../test/src/cores/div/style/internal/cascade/vars_dependency_collection.dart)、[清理读者](../../../../../test/src/cores/div/style/internal/cascade/reader_cleanup.dart)。
- 动画：[关键帧填充](../../../../../test/src/cores/div/style/internal/animation/keyframe_fill.dart)、[时钟开关](../../../../../test/src/cores/div/style/internal/animation/ticker_mode.dart)。
