# Div 拆分：实施与验收

**跟一个普通节点，从 [DivElement.createBox](../../../packages/core_widgets/lib/src/cores/div/element/style.dart) 开始。读独立引擎，从 [style/index.dart](../../../packages/core_widgets/lib/src/cores/div/style/index.dart) 开始。** [五步跟读一个 100 × 100 的盒子](../../../packages/core_widgets/lib/src/cores/div/element/README.md) · [旧路径与破坏性变更](migration.md) · [体积对账](SIZE.md)

`DivElement` 在建盒前读环境、父级当前帧和状态，调用 `StyleEngin.evaluate` 求目标，需要入场才合成第一帧。`RenderDiv` 常驻的是**当前已解析帧**，没有 `Style`、`Event` 声明、样式父链或时间线。向 `auto` 过渡时，盒子临时接收一次布局测量请求，消费、取消或离树后就清除。`StyleEngin` 的实例 API 已交付；普通 Div 复用求值逻辑，不额外实例化引擎。

只改输入、读取结果不需要 RenderBox、事件根或代替 RenderBox 的 Host 接口。下面四行放在能读取环境依赖的阶段：

```dart
final engine = StyleEngin(context, const .new(width: 48, onSelected: .new(width: 'auto')));
assert(engine.value.box.width?.pxPart == 48);
engine.selected = true;
assert(engine.value.box.width == null); // 清除固定宽度，哪一帧多宽由布局决定。
```

## 先选使用方式

| 你手上已经有什么 | 入口 | 可运行证据 |
|---|---|---|
| 一份 Style，希望自己画 | [StyleEngin.resolve](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart) 读 context，或 `resolveWith` 显式给亮度和断点宽度 | [自绘 Slider](../../../packages/core_widgets/test/src/cores/div/style/engin/slider_test.dart)：轨道、进度、滑块各自复用，按住连续移动 100 次不求值 |
| 持续更新状态或父级快照 | `StyleEngin(context, style)`、`value`、`setStates`、`update`、`onChanged` | [独立使用](../../../packages/core_widgets/test/src/cores/div/style/engin/instance_test.dart)、[直连手工盒子](../../../packages/core_widgets/test/src/cores/div/render/resolved_boundary_test.dart) |
| 一只需要接收事件的 RenderBox | [EventEngin](../../../packages/core_widgets/lib/src/cores/div/event/README.md)，宿主负责命中、焦点和生命周期 | [独立按压、键盘和取消](../../../packages/core_widgets/test/src/cores/div/event/dispatcher_public_api_test.dart)，不创建 Div |
| 当前帧的完整样式 | [RenderDiv.resolved → applyStyle](../../../packages/core_widgets/lib/src/cores/div/render/render.dart)，直接作为子 RenderBox | [普通代理盒](../../../packages/core_widgets/test/src/cores/div/render/resolved_test.dart) 只传字面量快照；[离树、换父和释放](../../../packages/core_widgets/test/src/cores/div/render/resolved_boundary_test.dart) |
| 想自己把三者串起来 | [手工开关](../../../example/lib/main_engines.dart)：父盒接输入，子盒消费帧 | [按压、取消、选中和拆除](../../../example/test/src/pages/event_test.dart)，不用 Div |
| 需要环境、事件、继承、动画一起工作 | 使用 [Div](../../../packages/core_widgets/lib/src/cores/div/div.dart)；从 `Div.of(context).element` 或自身 Key 读取 [DivElement](../../../packages/core_widgets/lib/src/cores/div/element/element.dart) | [组件输入](../../../packages/core_widgets/test/src/cores/div/element/inputs_test.dart)、[首帧与通知](../../../packages/core_widgets/test/src/cores/div/element/public_api_test.dart)、[目标和当前帧示例](../../lib/examples/div/element.dart) |

[无需 Div 的组合回归](../../../packages/core_widgets/test/src/cores/div/render/independent_test.dart) 把三个公开入口接到一个真实盒子，送入指针，验证悬停、按下、选中与解绑。[传递依赖检查](../../../packages/core_widgets/test/imports_test.dart) 分别从三个入口遍历本包的导入、导出、条件分支与 part。聚合导出不是引擎之间的依赖。

## 一次输入如何到达屏幕

```text
StyleEngin.resolve / resolveWith ──────────────┐
StyleEngin(...) → update / setStates / selected ├→ evaluate → 目标快照
DivElement → 声明、逻辑父级、环境、交互 ──────────┘
  首挂：目标 → 可选入场采样 → 直接构造唯一的 RenderDiv
  更新：目标 → 可选时间线 → 当前帧 → 比较一次 → 本地失效 + 继承传播
手工宿主：RenderDiv.resolved(首帧) → applyStyle(新帧) → 本地失效
```

| 要查什么 | 源码与验证 |
| --- | --- |
| 哪些样式激活 | [StyleEngin](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart) → [分支顺序](../../../packages/core_widgets/lib/src/styles/style/variants.dart) → [声明读取](../../../packages/core_widgets/lib/src/cores/div/style/engin/spec.dart)。`resolve`、构造与 `update` 必传 context；`resolveWith` 必传明暗和断点宽度，不丢弃环境变体。 |
| 换父、透明夹层或捕获的主题 | [逻辑继承](../../../packages/core_widgets/lib/src/cores/div/element/inheritance.dart) 与 [作用域](../../../packages/core_widgets/lib/src/cores/div/style/internal/dependency_scope.dart)。显式覆盖截断对应字段，变量按键更新；[换父回归](../../../packages/core_widgets/test/src/cores/div/element/inheritance_test.dart)。 |
| 点击与焦点 | [物理命中](../../../packages/core_widgets/lib/src/cores/div/element/box.dart) → [交互状态](../../../packages/core_widgets/lib/src/cores/div/element/input.dart)、[焦点](../../../packages/core_widgets/lib/src/cores/div/focus/binding.dart)。普通空盒不分配派发器或焦点，显式语义优先；[真实焦点](../../../packages/core_widgets/test/src/cores/div/semantics/annotation_test.dart)。 |
| `auto`、百分比与入场 | [时间线](../../../packages/core_widgets/lib/src/cores/div/element/timeline.dart) 只请求测量；[真实布局](../../../packages/core_widgets/lib/src/cores/div/render/render.dart) 给出几何。`auto` 不被写成像素目标，百分比保留比例。[同时测量两轴和测量中换值](../../../packages/core_widgets/test/src/cores/div/style/internal/animation/snapshot_test.dart)。 |
| 换色是否重排 | [帧提交](../../../packages/core_widgets/lib/src/cores/div/render/frame.dart) 处理局部失效。[文字测试](../../../packages/core_widgets/test/src/cores/div/text/text_test.dart) 分别数盒布局和主排版器的 `layout` 调用，不能由它们推断底层段落重建次数。 |

## 这次切换的顺序

| 变更 | 落点 |
| --- | --- |
| `4bfa9dd8` | 先求值再建盒；把声明、事件集成、逻辑继承、动画和内容订阅移到组件节点，迁移调用方并删除原绑定。 |
| `a08ee9b8` | 拆开选区、正文的反向依赖；入场第一帧在构造前确定，按需回报自然尺寸。 |
| `8bf14047`、`bce0a5a4` | 正文实现不对外泄露。提供 `isContentClipped`、[源码阅读入口](../../../packages/core_widgets/lib/src/cores/div/README.md)和[可交互示例](../../docs/div/engines.md)。 |
| `9b12cbfc`、`2fa8c739` | 复用文字布局输入；盒快照只记录字段组，布局和绘制策略仍由渲染层决定。 |
| `1f5d7efc`、`67e62a87` | 直接测主排版调用，换色不重复调用 `layout`；隐式焦点语义在组件侧补齐，公开入口不再提供测试计数和编辑器接线。 |
| `efc0d97c` | 仅靠主题切换创建的临时时间线，在最后一个字段停表时释放。[连续明暗切换](../../../packages/core_widgets/test/src/cores/div/environment_test.dart)检查下一次仍可播放。 |
| `014b433e` | 区分声明写入与实际换绑：取消回调中重新指定旧事件也能阻止外层撤销，不丢原手势的取消通知。[引擎测试](../../../packages/core_widgets/test/src/cores/div/event/dispatch_reentrancy_test.dart)、[组件测试](../../../packages/core_widgets/test/src/cores/div/element/inputs_test.dart)。 |
| `fd838d1f` | 纯变量变化由时间线维护目标和待测尺寸，不让继承模块写入动画终点。连续换变量不重启时钟。 |
| `9f1b8c7e` | 节点协调卸载，输入模块负责释放。换父、退订、卸载分开验证，五个按需订阅通道维持现状。 |
| `9d8837e3` | [只有焦点来源的重建](../../../packages/core_widgets/test/src/cores/div/event/lifecycle_contract_test.dart)不等于撤掉事件。已按需创建的输入继续复用，焦点来源消失时再释放。 |
| `93f78c50` | 删除未被使用的裁剪探针和二次包装 Flutter `debugLayer` 的 getter，直接断言实际透明图层的复用和移除。见[体积对账](SIZE.md)。 |

## 为什么这样划分职责

| 位置 | 当前规则 | 容易误改的地方 |
| --- | --- | --- |
| [继承](../../../packages/core_widgets/lib/src/cores/div/element/inheritance.dart) → [时间线](../../../packages/core_widgets/lib/src/cores/div/element/timeline.dart) | 无变体变量时，只合并变量。已有时间线自己更新目标，并在需要时续接待测尺寸。 | 旧测量按目标身份校验。只替换目标不重新登记，会丢失 `auto` 终点；拿中间帧替换整个目标，也会改变终点。 |
| [组件输入](../../../packages/core_widgets/lib/src/cores/div/element/input.dart) → [事件引擎](../../../packages/core_widgets/lib/src/cores/div/event/engin.dart) | 撤声明可触发同步取消。区分“最近一次写入”和“是否更换回调”：重申原声明可以打断外层撤销，仍要结清同一手势的其他取消通知。 | 测试先复现了同一对象被误当成无操作的错误。反过来，`null → null` 并非撤声明，不得提前释放只有焦点来源的输入。 |
| [节点卸载](../../../packages/core_widgets/lib/src/cores/div/element/element.dart) | 失活可以重挂；退订只撤掉无人需要的反馈。永久卸载才依次断开焦点和继承边、解绑输入、清理时间线与订阅。 | 永久释放前先断开按压反馈。不要把仍在树上的退订改成销毁，不要让焦点的清理过程再要求重绘。 |

**订阅存储没有改。** 状态、变量、正文、选区、逐帧通知是五个可空引用，不是五个预建对象。未做混合场景的留存 A/B 测量，不主张合并比现状省内存。两处职责整理的[结构对照](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/STRUCTURE.md)不等于堆或速度结论。

## 首次挂载性能

本轮只记录[文档示例](../../lib/examples/div/performance.dart)里直接对照 Div 的三组：`SizedBox`、`SizedBox + ColoredBox`、`Text`。点击一次「开始测试」，每项从 `EmptyWidget` 换入 100 个新节点。清空不计时；不做预热，不丢首轮，不在计时区间遍历对象。下表对应的版本测完这六项后一起更新表格。比较 `(Div / Flutter − 1) × 100%`，正值表示 Div 较慢。

[结构检查](../../../packages/benchmarks/test/src/cores/div/first_mount/matrix_test.dart) 单独跑 17 个静态场景与列表，不改上面的测试路径。宽高与底色不建可变盒、稀疏字段表、绘制控制器、交互状态源或时钟。100 行文字的主排版器各布局一次；静态组件的排版输入从 200 份降到 100 份。100 个共享宽高盒子的完整绘制效果分类从 100 次降到 0 次。以上是操作次数，**不是时间降幅**。[结构复跑入口](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/STRUCTURE.md) · [原验收预算](budget.md)

同样有 100 个盒子，工作量也不同：

- **宽高**：本机 Flutter 的 `SizedBox` 直接给 `RenderConstrainedBox` 固定约束，叶子用父约束收紧即可。Div 还要确定逻辑父级和输入，查[声明缓存](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart)，在[简单叶子布局](../../../packages/core_widgets/lib/src/cores/div/render/render.dart)维护外框、内容原点和后代可用的百分比参照。命中缓存不等于跳过节点挂载。
- **底色**：这个对照是 `SizedBox → ColoredBox` 两个渲染对象对一个 Div，不能把相对耗时差全部归给样式计算。
- **文字**：两侧各有 200 个 Element、100 个渲染对象。Div 还要安装[自绘内容](../../../packages/core_widgets/lib/src/cores/div/render/content.dart)并登记[文字环境](../../../packages/core_widgets/lib/src/cores/div/text/binding.dart)。已验证静态文字只调用主排版器一次，但没有把整批差值归因到某个函数。

### 这次按钮的读数

Windows x64，Flutter 3.50.3 / Dart 3.14.3，`flutter_tester` Debug/JIT。两次分别用独立进程跑[同一个按钮用例](../../test/performance_test.dart)，记录首次点击时表格的三项耗时差。每项复用一个声明，切入 100 个新节点。每组固定先 Flutter、后 Div；不是轮换取优、不是扣减空树、不是多轮统计。

| 相对同轮 Flutter，正数较慢 | 宽高 | 宽高 + 底色 | 文字 |
| --- | ---: | ---: | ---: |
| 重构前 `8cf986b1` | +131.4% | −3.8% | +80.2% |
| 重构后 `a701a0d9` | +108.2% | −36.0% | +95.3% |

同一候选在文档全量测试中也会经过这个按钮，记录为 +106.6%、−32.1%、+69.4%；集成至 `eecfdc41` 的全量测试记录为 +104.1%、−29.3%、+98.7%。**这不是第二套计时路径，也不拿它换掉上表的独立运行结果。** 单次样本中宽高、文字仍慢，文字在两次执行中波动明显。不能由此证明稳定改善或退化；未启动桌面应用，未作本次 Profile/AOT、分配总量与 GC 后留存验收。结构、功能、代码量可以分别判断，性能放行条件仍未验证。

在对应提交的 `docs/` 下只运行这个按钮用例：

```powershell
flutter test --no-pub test/performance_test.dart --plain-name "打开和重建时"
```

## 本轮回归

在隔离副本分别执行以下 8 个目录的全部测试，未重复累计复跑次数。以 `eecfdc41` 为起点，已纳入同期的样式选项和滚动条修复；`93f78c50` 只删除两个渲染测试探针并调整相应断言，`core_widgets` 全量在这一步之后运行。未纳入其后其他会话的工作区修改。

| 测试目录 | 通过 |
| --- | ---: |
| `packages/core_widgets` | 3,810 |
| `packages/benchmarks` | 53 |
| `docs` | 37 |
| `example` | 73 |
| `packages/material2_ui` | 471 |
| `packages/material2_ui/example` | 127 |
| `packages/win_ui` | 350 |
| `packages/win_ui/example` | 418 |
| 合计 | **5,339** |

- 静态分析在副本根目录运行 `dart analyze .`，无诊断。副本与 `93f78c50` 的受跟踪文件逐一核对，只有 `pubspec.lock` 因本地路径依赖 `el_docs` 从 0.0.1 解析为 0.0.2 而不同。没有改动仓库锁文件。
- `packages/benchmarks` 设置 `MOUNT_N=100`、`MOUNT_MODE=shared`、`MOUNT_COUNTS=1`、`VAR_N=100`，关闭 `MOUNT_HEAP` 和 `VAR_HEAP`。与两处职责整理前的 `014b433e` 相比，42 条结构记录逐字段一致。不代表存活堆相同。
- 本页和[迁移示例](migration.md)开头的两个 Dart 片段另用 `package:core_widgets/cores.dart` 的公开导入执行，两项通过，不计入上表。
- `docs` 下运行 `dart tool/api.dart --check`，17 页、100 个导出、1,205 个成员。Flutter Web Release 预览和 VitePress 站点均构建成功；检查 54 个 HTML 文件、74 处预览引用和 3,291 个站内链接及锚点，没有找不到的预览或目标。这是静态产物检查，不是桌面应用实机测试。

## 历史记录：不是本次候选的耗时与回归结果

**[原计划](PLAN.md#2-持续更新状态从外面送进来)要求引擎能持续更新，[审核稿](REVIEW.md)第 1 节建议首版只交付两个静态入口。** `0f58621c` 只实现了后者；`ca3ee238` 补齐实例，把原来在 `StyleSpec.resolve` 里的求值移回 [StyleEngin](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart)。审核基线 `7b31313`，本轮从 `dbe89d36` 开始。

[首个提交](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/commit_test.dart) `09148d04` 只做复现和计数，表中前三例在修复前都失败。后三例是实现实例入口后补的百节点回归。

| 反例 | 原结果 | 现在 |
|---|---|---|
| 父红 → 子绿遮挡 → 父蓝 → 撤下绿 | 子级回到旧红 | 以前 `292c17c1` 刷新父快照；现在不缓存旧父帧，撤下时直接读父节点的蓝色 |
| 同一读者依次只读 hasTap、isSelected、hasTap | 最后缺按压通知 | `5425f5e4` 读者集合按本次依赖更新，派发器 1 → 0 → 1；按下、释放各通知一次 |
| 一次父提交同时改变量和颜色，子有变体变量 | 同一子两次求值、两次提交，第二次才带主题信息 | `3cd9e90f` 合并字段、变量和主题掩码，一次访问、至多一次完整求值。无关读者不重建；新提交和其他根不被挡住 |
| 逐行新建 100 个显式空样式 | 100 次结果构建 | `269c0a6a` 共享初始快照，0 次构建，仍有 100 个真实挂载、100 次布局。[空和非空来回切换](../../../packages/core_widgets/test/src/cores/div/style/internal/cascade/commit_test.dart)四次都重新布局 |
| 一份静态声明放到 100 个非默认父级下 | 100 份本地盒 | `0d76aedf` 只保留 1 份本地盒，宽高各 1 份尺寸，逐个父级核对文字、图标、变量。作为变体仍逐字段覆盖，不能拿整盒替换基础层 |
| 逐行新建 100 个静态宽高声明 | 每份声明先建一张字段表 | `a4139e25` 默认继承下直接写入，0 张表。缓存仍按声明身份区分，再用作变体时首次建表。[核对表的创建时机](../../../packages/core_widgets/test/src/cores/div/style/engin/spec_test.dart)和[全部 52 个字段的结果](../../../packages/core_widgets/test/src/cores/div/style/style_test.dart) |


### 历史 Profile 与检查

**[旧版 100 个新节点实测](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/CURRENT.md)**（`a4139e25`，Windows Profile，完整 UI 帧 P50）。比同轮 Flutter 慢记为正数，快记为负数：

| 每次从空树切入 | 宽高 vs SizedBox | 宽高加背景 vs SizedBox 包 ColoredBox | 单行文字 vs Text |
|---|---:|---:|---:|
| 复用声明，但挂新节点 | +40.2% | −5.9% | +9.9% |
| 每行新建同值声明 | +103.9% | +25.4% | +12.0% |
| 每行新建不同值声明 | +101.3% | +23.8% | +10.9% |

复用宽高的完整帧约为官方的 1.40 倍；按[原稿](budget.md)扣同轮空对照后的比值约为 1.70，超过原目标 1.35。逐行新建同值宽高的完整帧仍是官方的 **2.04 倍**。实际列表首屏、滚入各只挂 10 行，分别比官方多 17、6 µs，不能当成 100 行的成绩。13 项 UI 均未通过同版自比校准；13 项 raster 满足帧预算。[按需建表前](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/DIRECT.md)和[最初的实例版](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/RESULTS.md)单独保留。

### 旧版回归检查和资源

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
