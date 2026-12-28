# 样式拆分体积对账

口径见 [budget.md 第 2 节](budget.md#2-代码量基线)。使用 Git 对象计数，手写行包含注释、空行；“辅助”剔除空行和整行 `//`。沿用原稿上限，不用审核稿放宽后的口径。

## DivElement 切换点：声明与时间线移出渲染盒

重构前为 `8cf986b1`。**仅本轮**按提交清单统计；**集成**为 `93f78c50` 的实际目录，包含并行的样式选项删除和鼠标拖动改动。两列都计入同一份目录外接线。测试探针、移出的实现和全部 part 均在统计内。

| 指标 | 重构前 | 仅本轮 | 集成 | 原稿上限 |
| --- | ---: | ---: | ---: | ---: |
| 范围内手写文件 / 行 | 104 / 19,348 | 103 / 19,019 | 103 / 19,033 | — |
| 范围内辅助行 | 14,395 | 14,206 | 14,219 | — |
| 手写，包含本次范围外接线净额 | 19,348 | 18,998 | 19,012 | 19,100 |
| 辅助，包含本次范围外接线净额 | 14,395 | 14,185 | 14,198 | 14,200 |
| 生成文件 / 行 | 4 / 1,223 | 4 / 1,223 | 4 / 1,203 | 1,350 |
| 手写含接线 + 生成 | 20,571 | 20,221 | 20,215 | 20,450 |
| 手写 class 声明 | 160 | 152 | 152 | 163 |
| [StyleEngin 入口](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart) | 295 | 295 | 295 | 300 |
| [RenderDiv 主文件](../../../packages/core_widgets/lib/src/cores/div/render/render.dart) | 1,500 | 906 | 906 | 1,500 |
| [DivElement 主文件](../../../packages/core_widgets/lib/src/cores/div/element/element.dart) | 345 | 342 | 342 | — |

`93f78c50` 的辅助行只余 **2 行**，不包括后续工作区改动。合入并行改动后一度是 14,203，删除未使用的裁剪探针和二次包装 `debugLayer` 的测试入口，净减 5 行辅助代码。现在[透明度测试](../../../packages/core_widgets/test/src/cores/div/render/opacity_test.dart)与[文字测试](../../../packages/core_widgets/test/src/cores/div/text/text_test.dart)直接检查 Flutter 的真实图层，其他类型的残留层不再被过滤为 null。

目录外的净额为 −21 手写 / −21 辅助。下面是全部混合文件（相对 `packages/core_widgets/lib/src/cores`），不重复扣除历史接线：

| 路径 | 手写增减 | 辅助增减 |
| --- | ---: | ---: |
| `editable/state.dart`、`editable/view.dart`、`menu/menu.dart`、`selection/box/index.dart`（各 +1） | +4 | +4 |
| `selection/box/selectable.dart` | −8 | −7 |
| `selection/core/core.dart` | +25 | +16 |
| `selection/core/participant.dart` | −68 | −55 |
| `selection/core/types.dart` | +26 | +21 |

### 职责变了多少

- 包括全部 part，`div/render/` 4,284 → 3,207，`div/element/` 383 → 1,417，`div/style/` 3,674 → 3,438，`div/text/` 2,061 → 2,040。渲染目录与 Element 合起来只减少 43 行，主要变化是**谁负责求值、继承和时间线**，不是把一个大文件拆短。
- 仅本轮 `div/event/` 3,443 → 3,447。实际创建的事件引擎多一个写入序号，未接入事件的节点不创建它。组件一侧的接线在 [input.dart](../../../packages/core_widgets/lib/src/cores/div/element/input.dart) 和 [box.dart](../../../packages/core_widgets/lib/src/cores/div/element/box.dart)。现行入口直接导出已有的 `DivElement`，撤掉 `DivRenderObserver` 和 `DivStyleBinding`，没有新增宿主协议。
- 整个 `core_widgets/lib` 只计本次改动：手写 394 文件 / 71,839 行 → 393 文件 / 71,489 行，生成仍是 8 文件 / 1,686 行。`93f78c50` 含同期其他提交的总量为手写 393 文件 / 71,607 行、生成 8 文件 / 1,666 行。
- 复核清单：从 `8cf986b1` 起逐次应用[实施记录](README.md#这次切换的顺序)中的运行时提交。另计 `8cf986b1`、`ce43bafc`、`ce9abbcf` 的测试及 `a701a0d9` 的导读。用 `git diff-tree --no-commit-id --no-renames -r --numstat <sha>` 查增删，用 `git ls-tree -r` 和 `git cat-file --batch` 读 Dart 文件。范围内含 `src/foundation/benchmark_probe.dart`；历史 `src/cores/style/` 和 `src/cores/event/` 的迁移文件只计算一次。

### 本轮代码与验证规模

从首个测试提交到 `93f78c50`，按上面的提交清单逐笔累计（文件数去重，移动计为删除和新增）。不混入并行提交，也不含单独同步并行改动的 `e206ce64`、`eecfdc41` 以及当前计划文件。这里的改动行数不是最终文件大小。

| 范围 | 路径数 | 新增 | 删除 |
| --- | ---: | ---: | ---: |
| core_widgets/lib 下的 Dart | 67 | 2,552 | 2,902 |
| core_widgets/test | 55 | 1,704 | 1,306 |
| 其他包的测试 | 6 | 10 | 5 |
| 基准 Dart | 12 | 100 | 43 |
| 文档站示例、测试与工具 | 6 | 105 | 14 |
| 文档站生成的示例目录 | 1 | 1 | 0 |
| Markdown（不含本目录） | 23 | 369 | 544 |

## 历史：从一次解析到持续更新

| 同一职责范围 | 基线 `7b31313` | 一次解析 `0f58621c` | 实例 `0d76aedf` | 直接取值 `965e3b78` | 延后建表 `a4139e25` | 原稿上限 |
|---|---:|---:|---:|---:|---:|---:|
| 手写（含目录外接线） | 18,804 | 19,170 | 19,054 | 19,046 | 19,073 | 19,100 |
| 辅助（含目录外接线） | 13,977 | 14,315 | 14,176 | 14,169 | 14,190 | 14,200 |
| 生成 | 1,246 | 1,259 | 1,259 | 1,259 | 1,259 | 1,350 |
| 总行数 | 20,050 | 20,429 | 20,313 | 20,305 | 20,332 | 20,450 |
| 手写 class | 162 | 161 | 160 | 160 | 160 | 163 |
| 引擎入口 | — | 105 | 290 | 290 | 297 | 300 |
| RenderDiv 主文件 | 2,099 | 2,282 | 1,473 | 1,473 | 1,473 | 1,500 |

`a4139e25` 手写、生成合计较基线增加 282 行（1.41%）。只新增一个公开类 `StyleEngin`。范围内保留了同期菜单提交 `94191b33` 的 `box_insets.dart` 净增 1 行，不用其他任务的删减抵扣。整个 `core_widgets/lib` 含并行工作，此时为手写 388 文件 / 71,056 行、生成 8 文件 / 1,722 行，总计比基线少 582 行，不能拿它当样式任务的增量。

### 增量从哪里来

| `0f58621c` → `0d76aedf`（相对 lib/src） | 手写增减 | 辅助增减 |
|---|---:|---:|
| styles/style/ | +64 | +49 |
| cores/style/ | −139 | −153 |
| cores/div/style/ | −7 | −6 |
| cores/div/render/div.dart | −809 | −641 |
| cores/div/render/ 其余（**含全部 part**） | +774 | +610 |
| cores/div/ 其余 | +1 | +2 |
| **合计** | **−116** | **−139** |

这六组和未变化的其他组共 103 个手写文件、19,088 行、14,207 辅助行。按原稿加入下列目录外接线（−34 / −31）得到表头数字。复核：`git diff --numstat 0f58621c 0d76aedf -- packages/core_widgets/lib`。

再到 `965e3b78`，[spec.dart](../../../packages/core_widgets/lib/src/cores/div/style/engin/spec.dart) 直接读取非空属性（手写 +48、辅助 +47），[field_spec.dart](../../../packages/core_widgets/lib/src/cores/div/style/engin/field_spec.dart) 删除逐字段取声明的分派（−56、−54），净变化为 −8、−7。计入接线前为 103 个手写文件、19,080 行、14,200 辅助行。两次均从 Git 对象统计，不按工作区文件大小估算。该改动的[耗时对照](../../../packages/benchmarks/test/src/cores/div/first_mount/style_engin/DIAGNOSTICS.md)不作为通过依据。

`a4139e25` 改成在第一次需要字段表时才分配。`engin.dart` 决定何时可以直接写入（+7 / +7），`spec.dart` 让两条路径共用一次字段定义（+16 / +12），`benchmark_probe.dart` 增加断言计数（+4 / +2）。计入接线前：103 个手写文件、19,107 行、14,221 辅助行。没有增加类，也没有把运行时工作藏进测试代码。

- [StyleEngin](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart) 现在持有持续更新的输入和结果，直接实现 `evaluate`。删掉 `StyleSpec.resolve`，没有给普通 Div 增加实例。[StyleSpec](../../../packages/core_widgets/lib/src/cores/div/style/engin/spec.dart) 只管稀疏声明、位图和复用：每份已编译声明增加一个可空盒子引用，不复制父快照。
- 删除 `FieldSpec` 类、运行时元数据表和每字段的读写闭包。现有 `TransitionField` 自带继承和刷新标记，[字段读写](../../../packages/core_widgets/lib/src/cores/div/style/engin/field_spec.dart)用穷尽匹配。没有用生成代码补回被删掉的表。
- [绑定](../../../packages/core_widgets/lib/src/cores/div/element/style.dart)沿用包内扩展，普通调用方不再看见组件的配置、时钟、父级和环境位入口。输入与时间线是两个库内私有扩展，不产生节点对象。测试扩展也算入行数。该绑定现已移入 DivElement。`aec8fbfc` 单次提交主文件少 807 行，所有 Dart 实现合计只少 33 行。

### 本轮新增的验证代码（不计入运行时上限）

对比 `0f58621c` → `3437416e`。下面列出可执行验证、启动器与直接相关的示例，不把生成的 Profile 二进制或压缩记录换算成源码行数。

| 范围 | 文件 | 新增 | 删除 |
|---|---:|---:|---:|
| core_widgets/test 下的 cores/div 和 cores/style | 12 | 603 | 113 |
| first_mount 测试与离线报告 Dart | 4 | 76 | 19 |
| 隔离桌面、进程校验与采样启动器（PowerShell / C++） | 3 | 302 | 0 |
| 文档站 div 页面、演示和用例 | 6 | 145 | 38 |
| 根示例 main_engines 和事件用例 | 2 | 128 | 1 |

按 `git diff --numstat`，排除菜单提交 `94191b33` 独占的 `div/render/layout_test.dart`；共享的 `docs/test/widget_test.dart` 只计 `802159fa` 的 +4 / −1。

其后 `965e3b78` 在已有的 [style_test.dart](../../../packages/core_widgets/test/src/cores/div/style/style_test.dart) 增加逐字段对照及顺序断言（+92 / −32），并等行更新两份源码导读。没有把中间其他提交的事件用例算进来。

`a4139e25` 另增 [spec_test.dart](../../../packages/core_widgets/test/src/cores/div/style/engin/spec_test.dart) +43 行、`style_test.dart` +7 / −2 行和 [matrix_test.dart](../../../packages/benchmarks/test/src/cores/div/first_mount/matrix_test.dart) +2 行，锁定完整结果和字段表首次分配时机。

## 第一版历史记录：只有一次解析

以下只描述 `7b31313` → `0f58621c`，不代表当前 API 或验收状态。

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
