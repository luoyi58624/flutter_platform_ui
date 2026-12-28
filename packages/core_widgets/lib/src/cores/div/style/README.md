# 从 Style 到 ResolvedStyle，再到 Div

**读引擎，从 [index.dart](index.dart) 的第一条导出进入 [StyleEngin.evaluate](engin/engin.dart)。** 如果只想知道一份 `Style` 最终算出了什么，读到 `ResolvedStyle` 就够了，不必跟进 Div。

- **`engin/`：计算目标样式。** [StyleSpec._read](engin/spec.dart) 读取声明 → [write](engin/field_spec.dart) 写入命中字段 → [ResolvedStyleBuilder.build](engin/builder.dart) 生成结果。[字段掩码](engin/bit_mask.dart)和[继承变量快照](engin/inherited_vars.dart)也在这里。可直接看[独立使用示例](engin/README.md)。
- **`internal/`：Div 如何使用结果。** [CascadeTick](internal/cascade/tick.dart) 在目标已经算出后才负责动画采样和帧间比较，[DamageRouter](internal/damage.dart) 决定如何刷新并向后代传播变化。引擎不依赖这一层。
- **根目录：公开入口和环境。** [StyleContext](context.dart) 供 `Div.of(context)` 读取视图状态；[明暗主题](theme_mode.dart)和[断点](breakpoint.dart)提供环境输入。哪些名字对外可用，由 [index.dart](index.dart) 的 `show` 列表决定。

## 从一行声明开始下断点

```dart
const sample = Div(style: .new(width: 48, height: 8, bgColor: .new(0xff0066cc)));
```

第一次只看这个没有子节点、没有变体的盒子。把它放在空间足够的 `Center` 下，从空树切入：

1. [Div.createRenderObject](../div.dart) → [bindElementHost](../render/binding.dart)：取声明和环境，登记逻辑父级。这里还不知道完整父链，不先算一遍。
2. [RenderDiv.attach](../render/div.dart) → [`_attachStyle`](../render/binding.dart)：找到父级这一帧的结果。预装子树若比父级先挂上，等父级提交后才继续。
3. [`_reresolve`](../render/timeline.dart) → [StyleEngin.evaluate](engin/engin.dart)：第一次在默认继承下用这份声明，跟进 [`StyleSpec._read`](engin/spec.dart)。它对 `width`、`height`、`bgColor` 各调用一次 [`write`](engin/field_spec.dart)，把前两项转成尺寸，把最后一项写到 `box.bgColor`。这里不建字段表。再用同一份声明和默认输入，可以直接取得缓存结果。
4. [`_commitResolved` → `performLayout`](../render/div.dart)：没有动画，直接提交目标。`_layoutSizedLeaf` 在父约束下得到 48 × 8。把父级换成更小的紧约束，布局尺寸会变，样式目标不必变。

第二遍只改背景色。看 [`CascadeTick.diff`](internal/cascade/tick.dart) 和 [`DamageRouter.route`](internal/damage.dart)：`bgColor` 只要求重绘，改 `width` 则要求布局。可用[红色换蓝色、再改成 50% 宽](../../../../../test/src/cores/div/render/resolved_test.dart)验证。这个用例直接传入快照，从第 4 步开始，前 3 步都不走。

## 什么时候看哪一层

[Style](../../../styles/style/style.dart) 是声明，`_targetResolved` 是目标，`_committedResolved` 是[渲染](../render/README.md)和后代继承实际使用的当前帧。过渡刚启动时，目标可能已经变了，但这一帧的像素还没变。

| 阶段 | 代码 | 输入输出 |
| --- | --- | --- |
| 1. 收集 | [DivElement](../element/element.dart)、[Div](../div.dart) → [绑定](../render/binding.dart) / [交互反馈](../render/input.dart) | 声明、逻辑父级、受控位、环境和交互事实。`_flushInputs` 先完成一次提交，再通知读者。 |
| 2. 目标 | [`_reresolve`](../render/timeline.dart) → [StyleEngin.evaluate](engin/engin.dart) → [ResolvedStyleBuilder](engin/builder.dart) | 直接用已采集的状态，与独立入口共用同一份级联，不创建第二个状态持有者。只读父级的 committed，不读取父级的动画终点。 |
| 3. 当前帧 | `_syncKeyframes`、[CascadeTick.tick](internal/cascade/tick.dart) | 先叠加关键帧，再对需要的属性过渡。无时间输入时直接使用目标。 |
| 4. 提交 | [`_commitResolved`](../render/div.dart) → [DamageRouter.route](internal/damage.dart) | 在这里汇合手工 `applyStyle`、静态目标和动画。已有可信差异则复用，否则用 `CascadeTick.diff` 比较。 |
| 5. 时间推进 | `_onAnimTick` / `_onKeyframeTick` → [`_commitSample`](../render/timeline.dart) | 只按采样差异提交，不再解析 Style。 |
| 6. 使用值 | [RenderDiv.performLayout](../render/div.dart) | 用真实约束和内容算盒子。`'auto'` 不是引擎提前猜出的像素值。 |

## 多条声明同时命中，哪条生效？

- [DivState](../../../styles/style/variants.dart) 的位表示条件，[FieldMask](engin/bit_mask.dart) 的两段 30 位按 `TransitionField` 下标表示属性。不要把两套下标混用。`StyleSpec.of` 通过 `Expando` 按声明身份取缓存，`declarations` 和 `declaredMask` 分别按需生成；不要原地修改声明和嵌套集合。
- `StyleVariants._scan` 按层展开变体。先应用基础声明，再应用路径上所有条件都满足的分支，即 `(stateBits & conditions) == conditions`。同一字段后写覆盖先写，深层晚于浅层。同层先看父分支顺序，再看 `_priority`。
- **同级从低到高**：`xs → sm → md → lg → xl → onHover → onTap → onFocusWithin → onFocus → onFocusVisible → onSelected → onDark → onDisabled`。例如同时命中时，二级的 `onSelected.onDark` 可以盖掉一级的 `onDisabled`。禁用会抑制悬停和按压。只有声明树引用了明暗或[断点](breakpoint.dart)才订阅对应环境，嵌套引用也算；多个断点可以一起命中。
- **不能按普通字段覆盖的声明**：`transition` 和 `animation` 各取最后一个不为 null 的列表，`[]` 表示清除。一个字段被多个过渡覆盖时取最后一个。`vars` 按键合并。`onSelection`、`starting` 各有独立处理。`validateConfiguration` 禁止在变体、断点、选区、入场或关键帧中配置 `options` 和 `textOptions`，包括未激活的嵌套层。

## 什么可以继承，什么只在本层生效？

[ResolvedStyle](../../../styles/style/resolved.dart) 不可变。`ResolvedStyleBuilder.fromParent` 创建子节点的结果，`fromExisting` 则在已有帧上改动。每组第一次写入时才分配缓冲区，结果相等时保留原引用。`CascadeTick` 跳过相同引用的字段组。无动画的首次提交可以跳过本来就要做的布局和绘制标记，但不能漏掉滤镜的合成标记和必要的继承变化。

| 分组 | 从哪里取值 |
| --- | --- |
| `box` | 本层初值。包括尺寸、间距、装饰、裁剪、透明度、变换和滤镜。 |
| `inheritedBox` | 继承父级的方向、光标、指针事件、图标尺寸和图标颜色。 |
| `textStyle`、`textAlign` | 共享父级的 Flutter `TextStyle`，另行继承段落对齐。 |
| 局部文本字段 | `softWrap`、`textOverflow`、`maxLines`、`textDecorationLine`、`textBackgroundColor` 从 null 开始，不用先从父级文本样式中剥离。 |
| `local` | 本层渲染选项、文本选项、`userSelect` 和选区颜色参与完整相等比较，不参与继承值比较。 |
| [inheritedVars](engin/inherited_vars.dart) | 在父表上按键合并基础层和命中的变体，适用时调用 `ElMergeModel.mergeValue`。结果相等则复用上一份。 |

[Dimension.parse](../../../styles/style/dimension.dart) 接受数字、数字字符串、百分比和已有尺寸。`'auto'` 及非法值会得到 null。动画内部可以插出像素和比例混合的尺寸，但不支持直接传 `calc(...)` 字符串。百分比和混合尺寸要到布局时才有有限的参照值。构建器会清除负的宽、高、行高和非正的最大行数。

## 目标变了，哪一帧开始显示？

- **过渡**：[StyleAnimationDriver](internal/animation/driver.dart) 为每个活动字段跟踪一份 [FieldAnimation](internal/animation/field_animation.dart)。当前值等于目标则取消残留过渡。终点不变时沿用原进度，改终点时从已提交值重新开始。离散字段立即生效。普通过渡时长和延时都为零时同步提交；时长为零仍要遵守非零延时。
- **入场与自动尺寸**：第一次挂载先求目标，`_maybeStartEnterTransitions` 再把符合条件的 `starting` 值用于首帧。重挂不重新入场。宽高涉及 `auto` 时，由渲染侧保留起始盒尺寸或在真实布局中测量终点。参见[几何与布局](../render/README.md#geometry-and-layout)。
- **主题**：强制主题过渡使用指定时长、曲线和零延时。`inheritedThemeAnimationMask` 中的字段已经是父级这一帧的采样，直接提交并取消本地对应过渡，否则越深的后代越滞后。
- **关键帧**：[KeyframeRunner](internal/animation/keyframe_runner.dart) 按列表位置匹配轨道。帧相同但计时变化时保留进度，帧变化时重建。缺失端点取目标值，重叠字段以后面的轨道为准。首次提交前就要采样，包括撤下轨道后恢复原值。只有本帧实际贡献的字段才抑制本地过渡；延时期间没有向后填充时仍显示基础值。
- **时钟**：过渡和关键帧各有 [AnimationClock](internal/animation/frame_clock.dart)，共用一份 TickerMode 订阅。第一个时钟启动时订阅，最后一个停止时释放。

## 哪些变化要重新布局或传给后代？

1. [TransitionField](../../../styles/style/transition.dart) 标明继承、布局和绘制；[StyleSpec](engin/spec.dart) 读取非空声明，[FieldSpecs](engin/field_spec.dart) 负责快照读写和插值。`DamageRouter` 分别检查布局与绘制位图。变换、变换原点和裁剪变化还会重算语义与溢出命中边界。合成、光标、裁剪监听和内容刷新由渲染宿主处理。
2. [DamageRouter](internal/damage.dart) 把父快照、改变的继承字段、变量和主题采样合成一份 [InheritedDelta](internal/inheritance/inheritable_node.dart)。[SubtreeWalker.walkWithState](internal/inheritance/subtree_walker.dart) 只访问最近一层继承节点，也会沿跨渲染树的逻辑父子关系查找。
3. `reresolveFromInheritance` **先保存新父值，再排除被本层覆盖的字段**。例如父红、子绿，父改蓝时子不必重画，但撤下绿色时必须能恢复蓝色。固定快照节点不接收上游变化。
4. 只变变量且没有变体变量时，仅替换变量组。字段、变量和主题一起变时，每个直接子节点至多完整求值一次，只继续传递实际变化。回调发起的新提交单独处理，不用全局位图或帧内去重把它挡住。

[InheritedVars](engin/inherited_vars.dart) 假定键、值和声明都不可变。大表只覆盖少数键时，复用规范化的基础表，已合并值存在单层只读覆盖表中；覆盖较多则转成平表。比较兄弟节点时可以复用基础表的差异，仍须检查各自的覆盖表。提交时只有同一输入快照才可复用先前的相等性判断，不能因此改变订阅和重建时机。

## 谁订阅，什么时候重建？

[Div.of(context)](context.dart) 按实际读取的内容订阅。[StyleDependencyScope](internal/dependency_scope.dart) 定位宿主，在读者离树或移动时清除订阅。

| 读取 | 订阅行为 |
| --- | --- |
| 状态属性 | [DivStateSource](internal/state/state.dart) 为每个读者合并同一帧读取的位。后续帧第一次读取时重置，只有变化位与订阅位相交才通知。 |
| `getVar<T>(key)` | [VarsBuildDependents](internal/state/vars_dependents.dart) 也记录缺失或类型不匹配的键。单个读者直接保存；多个读者通过[共享索引](internal/state/var_index.dart)按提交合并变化的[键桶](internal/state/var_bucket.dart)。延后通知的读者保留原始基准值，只在因来源变化而重建前清除键。 |
| `textStyle` | `effectiveTextStyle` 把继承文字与本层装饰线、背景色和 `textOptions` 合并。段落对齐独立处理。 |
| `selectionStyle` | 沿逻辑祖先分别找前景和背景，订阅查找时访问的宿主。 |

[BuildDependencyPhase](internal/state/build_dependency_phase.dart) 记录更新来源。`persistentCallbacks` 期间只允许立即标记该来源在 Element 树中的后代，其他读者（包括跨 Overlay 的读者）延后到帧末通知。

## 要加字段或排查问题，先看哪些测试？

- 新增字段：核对公开声明及生成方法、枚举容量（0–59）、[声明提取](engin/spec.dart)、[读写与插值](engin/field_spec.dart)、快照分组、构建器和继承重置规则。接上真正的使用方并验证刷新标记。调试计数见 [BenchmarkProbe](../../../foundation/benchmark_probe.dart)。
- 字段和单位：[style_test.dart](../../../../../test/src/cores/div/style/style_test.dart)、[长度](../../../../../test/src/styles/style/dimension_test.dart)、[刷新](../../../../../test/src/cores/div/style/internal/damage_test.dart)、[公开入口](../../../../../test/src/cores/div/style/public_api_test.dart)。
- 状态与传播：[优先级](../../../../../test/src/cores/div/style/internal/cascade/cascade_test.dart)、[同批提交](../../../../../test/src/cores/div/style/internal/cascade/commit_test.dart)、[子树遍历](../../../../../test/src/cores/div/style/internal/inheritance/subtree_walker_test.dart)、[变量收集](../../../../../test/src/cores/div/style/internal/cascade/vars_dependency_collection_test.dart)、[清理读者](../../../../../test/src/cores/div/style/internal/cascade/reader_cleanup_test.dart)。
- 动画：[关键帧填充](../../../../../test/src/cores/div/style/internal/animation/keyframe_fill_test.dart)、[时钟开关](../../../../../test/src/cores/div/style/internal/animation/ticker_mode_test.dart)。
