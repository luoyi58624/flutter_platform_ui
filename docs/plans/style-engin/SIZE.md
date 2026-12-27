# 样式拆分体积对账

口径见 [budget.md `2](budget.md#2-代码量基线)，裁决见 [REVIEW.md](REVIEW.md#1-要交付什么)。运行时代码 `7b31313` → `0f58621c`。所有数字来自 Git 对象，不靠 IDE 的目录统计。行数包含注释、空行；“辅助”剔除空行和整行 `//`。

| 互斥范围（相对 core_widgets/lib） | 手写文件 | 原手写 → 新手写 | 新辅助 | 新生成 | 新手写 class |
|---|---:|---:|---:|---:|---:|
| src/styles/style/ | 18 | 2,727 → 3,003 | 1,890 | 791 | 20 |
| src/cores/div/style/ | 16 | 3,720 → 1,930 | 1,410 | 0 | 21 |
| src/cores/div/render/div.dart | 1 | 2,099 → 2,282 | 1,757 | 0 | 3 |
| src/cores/div/render/ 其余 | 10 | 1,977 → 1,965 | 1,517 | 0 | 16 |
| src/cores/div/event/ | 16 | 3,443 → 3,443 | 2,788 | 0 | 38 |
| src/cores/div/ 其余 | 22 | 4,342 → 4,043 | 3,215 | 0 | 36 |
| src/events/ | 3 | 422 → 422 | 185 | 468 | 5 |
| cores.dart + event.dart + style.dart | 3 | 74 → 74 | 59 | 0 | 0 |
| src/cores/style/ | 9 | 0 → 1,820 | 1,402 | 0 | 21 |
| src/foundation/benchmark_probe.dart | 1 | 0 → 222 | 123 | 0 | 1 |
| **小计** | 99 | 18,804 → 19,204 | 14,346 | 1,259 | 161 |

原范围 18,804 手写、13,977 辅助、1,246 生成、162 个手写类。`event` 目录此前移到 `div/event`，两版都独立计入事件行，不重计到 Div。声明算法、断点、主题、变量和探针移出后仍然计入。`RenderDiv` 主文件 2,282 行，两个公开计算入口所在的 `engin.dart` 105 行。

### 目录外接线

| 目录外文件（相对 lib/src） | 手写增量 | 辅助增量 |
|---|---:|---:|
| cores/editable/state.dart | -7 | -7 |
| cores/editable/view.dart | -2 | -2 |
| cores/scroll/refresh/ios.dart | +1 | +1 |
| cores/selection/box/index.dart | -1 | -1 |
| cores/selection/core/core.dart | -1 | -1 |
| cores/selection/core/host.dart | -1 | -1 |
| cores/selection/core/participant.dart | -18 | -17 |
| cores/text.dart | -1 | -1 |
| foundation/focus/focus.dart | +1 | +1 |
| foundation/focus/indicator.dart | -5 | -3 |

图标、图片及另几处导入切换为等行替换；查看完整文件清单及移动比例：`git diff --find-renames --name-status 7b31313 0f58621c -- packages/core_widgets/lib`。表外合计 −34 手写、−31 辅助。计入后职责范围 **19,170 手写、14,315 辅助、1,259 生成、合计 20,429**。相对旧版手写 +366、生成 +13，合计 +379（+1.89%）。原稿提出的 19,100 手写与 14,200 辅助目标没有达到；按审核稿如实列账，不把删注释、挪文件当优化。

全库 `core_widgets/lib`：手写 381 / 71,658 → 382 / 72,024（文件 / 行），生成 8 / 1,702 → 8 / 1,715。本轮开始时已经是 `dbe89d36`，比审核基线多 16 行（事件导出与目录调整），不算作本轮新增。相对开始版本，Dart 合计净增 363 行。

### 增减了哪些抽象

- 唯一新增公开类型是 `StyleEngin`。两个静态入口共用 `StyleSpec.resolve`；旧 `StyleResolver` 删除。`StyleVariants` 由原 `_VariantScan` 调整而来，供声明帮助方法、两种入口和 Div 复用，不由公共文件导出。`DivState` 移到声明侧，订阅对象留在组合侧。
- 删除 `InheritancePropagator`。`InheritedDelta` 是同批下传的源、字段、主题掩码和变量变化记录，`DamageRouter` 只启动一次遍历；不挂在每个节点。`LocalStyleValues` 是快照内可空的本地选项记录；无配置不创建。没有增加每个节点常驻的引擎、Host、配置转发器、监听列表或第二套提交实现。
- `RenderDiv.resolved` 与 `applyStyle` 是现有类型的新入口，和声明模式终身互斥。两者共用布局、绘制和提交。主文件实际 +183 行（+540/−357），含独立模式保护、输入合批、挂载顺序、定尺寸叶子和纯色直绘；未达到原提案的 1,500 行。它仍是组合入口的一部分，并非编译时完全无事件依赖。

### 测试与工具

以下按 `git diff --numstat dbe89d36 0f58621c`，以运行时代码冻结点为界；后续的采样记录、运行脚本、报告与本文件不计入这版体积。文档站只计 `git show --numstat 0f58621c -- docs`，不把同期另一笔按钮示例算进来。

| 非运行时范围 | 文件 | 新增 | 删除 |
|---|---:|---:|---:|
| core_widgets/test Dart | 30 | 2,317 | 124 |
| benchmarks/test Dart | 14 | 1,836 | 27 |
| Web 运行入口 CJS | 1 | 21 | 0 |
| 源码导读和迁移说明 | 5 | 143 | 52 |
| 基准说明（含堆报告） | 2 | 63 | 1 |
| 文档站页面、示例、校验工具和回归 | 11 | 258 | 24 |

`git diff --numstat` 另列一次二进制堆归档，不作代码行统计。计数没有使用压缩文件字节估算行数。
