# StyleEngin 拆分：实施与验收

**[原计划](PLAN.md#2-持续更新状态从外面送进来)要求引擎能持续更新，[审核稿](REVIEW.md)第 1 节建议首版只交付两个静态入口。** `0f58621c` 只实现了后者；`ca3ee238` 补齐实例，把原来在 `StyleSpec.resolve` 里的求值移回 [StyleEngin](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart)。审核基线 `7b31313`，本轮从 `dbe89d36` 开始。

只改输入、读取结果不需要 RenderBox、事件根或代替 RenderBox 的 Host 接口。下面四行放在能读取环境依赖的阶段：

```dart
final engine = StyleEngin(context, const .new(width: 48, onSelected: .new(width: 'auto')));
assert(engine.value.box.width?.pxPart == 48);
engine.selected = true;
assert(engine.value.box.width == null); // 清除固定宽度，哪一帧多宽由布局决定。
```

只算一次用 `resolve` 或 `resolveWith`。普通 Div 本身就有输入，不为每个节点另存一份实例。结构验证和[性能实测](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/CURRENT.md)分别报告：功能可用，UI 回归尚未通过校准。

读引擎从 [div/style/index.dart](../../../packages/core_widgets/lib/src/cores/div/style/index.dart) 第一条导出进入 [engin/](../../../packages/core_widgets/lib/src/cores/div/style/engin/README.md)。沿计划里的旧文件名查源码？看[旧路径 → 当前实现](migration.md#按旧计划找当前源码)。从一行 Div 出发？看[48 × 8 的四个断点](../../../packages/core_widgets/lib/src/cores/div/style/README.md)。

## 先选使用方式

| 你手上已经有什么 | 入口 | 可运行证据 |
|---|---|---|
| 一份 Style，希望自己画 | [StyleEngin.resolve](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart) 读 context，或 `resolveWith` 显式给亮度和断点宽度 | [自绘 Slider](../../../packages/core_widgets/test/src/cores/div/style/engin/slider_test.dart)：轨道、进度、滑块各自复用，按住连续移动 100 次不求值 |
| 持续更新状态或父级快照 | `StyleEngin(context, style)`、`value`、`setStates`、`update`、`onChanged` | [独立使用](../../../packages/core_widgets/test/src/cores/div/style/engin/instance_test.dart)、[直连手工盒子](../../../packages/core_widgets/test/src/cores/div/render/resolved_boundary_test.dart) |
| 一只需要接收事件的 RenderBox | [EventEngin](../../../packages/core_widgets/lib/src/cores/div/event/README.md)，宿主负责命中、焦点和生命周期 | [独立按压、键盘和取消](../../../packages/core_widgets/test/src/cores/div/event/dispatcher_public_api_test.dart)，不创建 Div |
| 当前帧的完整样式 | [RenderDiv.resolved → applyStyle](../../../packages/core_widgets/lib/src/cores/div/render/div.dart)，直接作为子 RenderBox | [普通代理盒](../../../packages/core_widgets/test/src/cores/div/render/resolved_test.dart) 只传字面量快照；[离树、换父和释放](../../../packages/core_widgets/test/src/cores/div/render/resolved_boundary_test.dart) |
| 想自己把三者串起来 | [手工开关](../../../example/lib/main_engines.dart)：父盒接输入，子盒消费帧 | [按压、取消、选中和拆除](../../../example/test/src/pages/event_test.dart)，不用 Div |
| 需要事件、父级、主题、过渡一起工作 | 沿用 [Div](../../../packages/core_widgets/lib/src/cores/div/div.dart) 和原有构造器 | [组合输入](../../../packages/core_widgets/test/src/cores/div/style/internal/state/inputs_test.dart)、[时序](../../../packages/core_widgets/test/src/cores/div/style/internal/animation/snapshot_test.dart) |

**从一行声明读源码**：在 [engin.dart](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart) 找 `evaluate`。一次性解析、实例更新和 Div 都从这里继承父值，按[声明优先级](../../../packages/core_widgets/lib/src/styles/style/variants.dart)把[非空字段](../../../packages/core_widgets/lib/src/cores/div/style/engin/spec.dart)写入 [ResolvedStyle](../../../packages/core_widgets/lib/src/styles/style/resolved.dart)。要跟踪 `width`，看[声明读取、覆盖和结果缓存](../../../packages/core_widgets/lib/src/cores/div/style/engin/README.md)；要跟踪什么时候布局或重绘，看[组合层](../../../packages/core_widgets/lib/src/cores/div/style/README.md)。[文档示例](../../lib/examples/div/engines.dart)让 Flutter 和 RenderDiv 使用同一份结果，不需要 Div。

- **环境和交互都是输入。** 不保存 context，不自动找父盒。`resolve`、实例构造和 `update` 按声明读取明暗和断点；`resolveWith` 的两个环境参数都必传。实例保留七种交互事实，按需重新求值。`e8193921` 修复嵌套声明的空算：只有 `onSelected.onHover` 时，未选中先悬停，组合与实例合计求值次数由 2 降到 0；选中后两边各算一次。
- **结果不是布局。** `'auto'` 清除已声明宽度，百分比保留比例。目标、当前帧、布局尺寸分开；无动画时前两个共用同一对象。过渡用的 auto 测量只在渲染侧，取消或换代会撤销。`RenderDiv.resolved` 不读取组合层输入、不建动画时钟，不会把两帧自动补间。
- **解耦的边界。** [依赖检查](../../../packages/core_widgets/test/imports_test.dart) 从两个引擎实现入口追踪包内 import、export、条件分支和 part；公共聚合导出另测。RenderDiv 仍有原来的声明构造器和事件兼容行为，独立的是快照模式的运行行为，不承诺整个渲染库能在删除事件目录后编译。两种输入终身互斥，发布模式也会拒绝混用。
- **兼容性变化。** 本地绘制、文字、选区和 userSelect 进入完整快照及相等比较。仅关心继承时改用 `inheritedValuesDiffer`。详见[迁移说明](migration.md)。

## 原计划的三条路径，实际在哪里执行

```text
一次解析：resolve(context, style) 或 resolveWith(style, …) ─┐
持续更新：构造 / selected / setStates / update → _commit ───┼→ StyleEngin.evaluate → ResolvedStyle
Div 组合：声明、父级当前帧、环境和交互 → _reresolve ─────────┘

手工宿主：当前帧 → RenderDiv.resolved / applyStyle → 提交 → 布局或重绘
Div 组合：目标   → 有动画才采样                    → 提交 → 布局或重绘
```

- **只算样式**：`ca3ee238` 将级联主体从 `StyleSpec.resolve` 搬回 [StyleEngin.evaluate](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart)，不是再加一次转发。实例通过 `_commit` 合批、验证输入、按命中变化求值、按结果变化通知。`2607e819` 覆盖七项布尔输入全部 128 种组合，并验证互斥规则，不只对比两个入口是否相等。
- **只画样式**：`aec8fbfc` 将组件配置、环境和父级更新收进[包内绑定](../../../packages/core_widgets/lib/src/cores/div/render/binding.dart)。手工盒直接从 `applyStyle` 到 `_commitResolved`。只有声明组合模式才从[时间线](../../../packages/core_widgets/lib/src/cores/div/render/timeline.dart)向引擎要目标，逐帧采样不重新求值。两种路径不会争抢输出。
- **按需接入事件**：在[组合方](../../../packages/core_widgets/lib/src/cores/div/render/input.dart)根据声明与读者决定是否需要事件派发器。独立事件入口不依赖样式；独立样式不要求注册输入根。[独立开关](../../../example/lib/main_engines.dart)中 `input.onTapChanged` 传按压事实，`style.onChanged` 传当前结果。两条线可以分别断开。

## 复现、修复与验证

[首个提交](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/commit_test.dart) `09148d04` 只做复现和计数，表中前三例在修复前都失败。后三例是实现实例入口后补的百节点回归。

| 反例 | 原结果 | 现在 |
|---|---|---|
| 父红 → 子绿遮挡 → 父蓝 → 撤下绿 | 子级回到旧红 | `292c17c1` 遮挡时刷新父快照，不因被遮挡的颜色而布局；撤下后为蓝 |
| 同一读者依次只读 hasTap、isSelected、hasTap | 最后缺按压通知 | `5425f5e4` 读者集合按本次依赖更新，派发器 1 → 0 → 1；按下、释放各通知一次 |
| 一次父提交同时改变量和颜色，子有变体变量 | 同一子两次求值、两次提交，第二次才带主题信息 | `3cd9e90f` 合并字段、变量和主题掩码，一次访问、至多一次完整求值。无关读者不重建；新提交和其他根不被挡住 |
| 逐行新建 100 个显式空样式 | 100 次结果构建 | `269c0a6a` 共享初始快照，0 次构建，仍有 100 个真实挂载、100 次布局。[空和非空来回切换](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/commit_test.dart)四次都重新布局 |
| 一份静态声明放到 100 个非默认父级下 | 100 份本地盒 | `0d76aedf` 只保留 1 份本地盒，宽高各 1 份尺寸，逐个父级核对文字、图标、变量。作为变体仍逐字段覆盖，不能拿整盒替换基础层 |
| 逐行新建 100 个静态宽高声明 | 每份声明先建一张字段表 | `a4139e25` 默认继承下直接写入，0 张表。缓存仍按声明身份区分，再用作变体时首次建表。[核对表的创建时机](../../../packages/core_widgets/test/src/cores/div/style/engin/spec_test.dart)和[全部 52 个字段的结果](../../../packages/core_widgets/test/src/cores/div/style/style_test.dart) |

[状态排序](../../../packages/core_widgets/test/src/cores/div/style/engin/spec_test.dart) 枚举 8,192 种原始掩码；[52 个字段](../../../packages/core_widgets/test/src/cores/div/style/engin/bit_mask_test.dart) 单独校验声明、删除、覆盖、继承、损伤及分段边界。[Web 核验](../../../packages/benchmarks/test/src/cores/div/first_mount/verify_web.dart) 在 Chrome Release 检查 60 个位置、32 组环境和交互、3 个发布模式保护。核心库、基准包、文档、根示例、两套品牌及各自示例的回归记录见下文。

## 首次挂载性能

**[100 个新节点实测](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/CURRENT.md)**（`a4139e25`，Windows Profile，完整 UI 帧 P50）。比同轮 Flutter 慢记为正数，快记为负数：

| 每次从空树切入 | 宽高 vs SizedBox | 宽高加背景 vs SizedBox 包 ColoredBox | 单行文字 vs Text |
|---|---:|---:|---:|
| 复用声明，但挂新节点 | +40.2% | −5.9% | +9.9% |
| 每行新建同值声明 | +103.9% | +25.4% | +12.0% |
| 每行新建不同值声明 | +101.3% | +23.8% | +10.9% |

复用宽高的完整帧约为官方的 1.40 倍；按[原稿](budget.md)扣同轮空对照后的比值约为 1.70，超过原目标 1.35。逐行新建同值宽高的完整帧仍是官方的 **2.04 倍**。实际列表首屏、滚入各只挂 10 行，分别比官方多 17、6 µs，不能当成 100 行的成绩。13 项 UI 均未通过同版自比校准；13 项 raster 满足帧预算。[按需建表前](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/DIRECT.md)和[最初的实例版](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/RESULTS.md)单独保留。

## 确定性检查和资源

| 范围 | 结果 |
|---|---:|
| core_widgets | 3,741 |
| benchmarks | 50 |
| docs | 34 |
| 根示例 | 72 |
| material2_ui / 示例 | 463 / 124 |
| win_ui / 示例 | 170 / 279 |
| **合计** | **4,933 项通过** |

按包串行跑完 8 套测试，不重复计入定向复测。隔离副本核对了 `a4139e25` 在 `packages`、`docs` 和 `example` 下的 1,437 份 Dart 源文件。依赖使用本机路径包 `el_docs` 0.0.2，仅在隔离副本把锁文件的 0.0.1 与实际版本对齐，未改仓库锁文件。

仓库根目录 `dart analyze .` 无问题。文档 API 核对通过（17 页、99 个导出、1,194 个成员）。文档站构建后检查了独立开关的代码片段及完整源码。Chrome 159.0.8154.112 无头 Release 检查返回 `check: ok`。

- [代码体积](SIZE.md)：`a4139e25` 计入全部移出实现与目录外接线，19,073 手写行、14,190 辅助行、1,259 生成行。合计 20,332 行，比基线增加 282 行。引擎入口 297 行，RenderDiv 主文件 1,473 行。手写类比基线少 2 个，公开类只新增 StyleEngin。规模满足原稿上限，不据此推断性能。
- [每节点内存](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/HEAP.md)：每行新建声明时，`a4139e25` 相对 `965e3b78` 的每行 GC 后堆净增分别少 175.36 B（等值宽高）、161.12 B（异值背景）、109.76 B（等值文字）。每个进程跟踪 2,100 对声明及缓存对象，卸载后均可回收。历史上 `0d76aedf` 复用声明的宽高场景比 SizedBox 多约 606 B。两组均为单独的 Debug 堆诊断，不能相加或当作 AOT 驻留内存。
- [首次挂载基准](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/README.md)以 100 个节点为主。文档页打开即测，没有开关、启动按钮或预热；正式自动化用独立进程做统计，二者不混在一起。提前给出已算目标只绕过求值的实验见[解析成本](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/DIAGNOSTICS.md)，没有在正式实现中留下测试分支。
- [实际节点和文字排版](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/STRUCTURE.md)：`a4139e25` 三种模式下的 110 组结构计数与 `0d76aedf` 一致。另断言 17 种静态场景的三种模式都不分配字段表。`0f58621c` 的框架插桩还核对过 100 个纯文本节点两侧各建 100 个正文段落，执行 100 次段落布局。这不是当前版本的耗时证据。
