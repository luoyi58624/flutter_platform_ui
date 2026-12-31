# 100 个节点的首挂基准

**当前组件路径**：[建盒前求值](../../../../../../../core_widgets/lib/src/cores/div/element/style.dart) → 单个 `_DivBox`（`RenderDiv` 的组件子类）→ 布局与绘制。看本版结构请读[操作次数和断言](STRUCTURE.md)。[文档页](../../../../../../../../docs/lib/examples/div/performance.dart)的一次点击是 100 行六项单轮切换；下面的独立 Profile、堆诊断和历史数据不能替代该表。

**[`a4139e25` 版实测结果](CURRENT.md)**：完整 UI 帧、没有提前使用同类节点的首轮、同版自比、空树开销和 raster 分列。这批 UI 校准未通过，不能据点估计判定没有退化。[直接读取声明版](DIRECT.md)与[先前的实例版](RESULTS.md)分别保留，不混算多批样本。

**看代码只跟一次切入。** [cases.dart](../cases.dart) 生成相同约束下两端的内容。[frames.dart](../frames.dart) 每次先卸载上一批，确认常驻父级下已是 `EmptyWidget`，下一帧换成空对照 C、Flutter F 或 Div D。计时范围从这一帧的引擎 buildStart 开始，包含构造、首次挂载、布局、绘制记录；不混进上一批节点的退场。raster 是同一帧的另一条线程，不能与 UI 相加再对比刷新率。

[结构用例](../matrix_test.dart) · [节点与真实排版计数](STRUCTURE.md) · [像素等价](../equivalence_test.dart) · [Windows 入口](../profile.dart) · [Web 入口](../profile_web.dart) · [离线报告](../report.dart) · [解析对照与逐项实验](DIAGNOSTICS.md) · [堆和分配](HEAP.md)

## 运行前先确定比较对象

| 入口 | 它能回答什么 | 不用来回答什么 |
|---|---|---|
| [文档示例](../../../../../../../../docs/lib/examples/div/performance.dart) | 点击一次“开始测试”依次测六项，比较各组 100 个新节点的相对耗时 | 不能用一次样本给版本放行 |
| `flutter test` 中的结构用例 | 新挂多少 Element / RenderObject，两侧尺寸、像素、命中和语义是否等价 | Debug/JIT pump 不是 Profile UI 帧 |
| `profile.dart` | 旧版、新版、官方三者分别要花多长时间 | 不用扣掉解析再报完整 Div |
| [manual.dart](../manual.dart) | 手工宿主用已知快照挂盒子，和完整 Div 的同轮差异 | 同时改变了宿主和接线，不能当纯解析成本 |
| [observer.dart](../observer.dart) | 无中途 GC 时的分配近似，强制 GC 后的存活增量 | 不在注册 GC 观察的进程里报告帧率 |

### 控制变量

- 主矩阵只有 N=100。`size` 是 48 × 8，`color` 是 48 × 8 加背景，`text` 是单行 Ag。`shared` 重用同一个 Widget 和声明，但 **Element、RenderObject 每轮都是新建**。`equal` 在计时帧中逐行 new 等值声明；`vary` 逐行变尺寸、颜色或内容。重复引用、等值新建和不同值新建不能平均。
- `list_vary` 指数据源 100 行，不是一次挂 100 行。列表宽高 320，行高 32，缓存范围 0；首屏 10 行，跳到 320 再挂 10 行，按下、释放各一帧。无业务点击。两边都是水平内边距 8、背景、文字和按压反馈。`Listener` 仅对照这个指针轨迹，不等于完整手势仲裁。
- 扩展项：空盒、显式空声明、单轴、120 × 32、紧约束、单色/半透明/全透明、字号颜色、中文、混排、RichText 和带文字的色块。空盒没有有效的异值列。语义开启、字体预用、首次使用和 Web 都是独立批次。
- 所有被计时的批量帧都在右下角画同一个 8 × 8 标记，清空帧移除，避免隐藏窗口对连续相同的全空图像走特殊路径。平衡 C/F/D 正反序，保留每个进程开头的 5 轮但不计分，后续 50 轮全部计入（含慢帧和普通 GC）；这是**自动化统计**，不是给示例预热几十轮。每帧记录 frame number 和切换相对 buildStart 的偏移，要求切换落在对应帧内。
- 帧数据不安装 GC 监听器，无法把某一慢帧归因于 GC。堆实验单独标记和重试。采样前等待忙碌结束可以，拿到耗时后挑样不可以。

## 在 Windows 复跑

在空的临时副本里构建，不改正在开发的 lib。下方路径相对仓库根，PowerShell 7，`$tmp` 指向本次专属临时目录，必须事先存在。基准只允许在独立的非输入桌面运行。**隐藏窗口本身不等于隔离**。用当前版本的 [native.ps1](../native.ps1) 和 [desktop.ps1](../desktop.ps1)，不要运行历史副本中的启动器。

1. 取 `0f58621c` 的 `docs/windows`、`packages/benchmarks` 和两个包的 pubspec。使用一个三成员 workspace（`docs`、`packages/core_widgets`、`packages/benchmarks`）。临时 docs 仅依赖 flutter SDK 和路径 `../packages/core_widgets`。运行 `flutter pub get`。**只在编译用的副本里**令 `packages/core_widgets/test/testing.dart` 单独导出 `export 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;`，避免旧版导出到重构后的测试探针路径。正常跑回归时不要改这个入口。
2. 将 [mount_desktop.h](../mount_desktop.h) 复制到临时 `docs/windows/runner/`，在 `main.cpp` 引入 `#include "mount_desktop.h"`，把 `wWinMain` 开头连接控制台的分支替换为 `if (!IsMountDesktop()) return 71;`。校验必须在初始化 Flutter 或创建窗口**之前**。把尺寸改成 `1080, 900`，`flutter_window.cpp` 的首次回调去掉 `this->Show();`。窗口不显示，仍要实际提交帧。勿只缩小窗口，否则 100 行可能绘制不全。隔离方式、机器、DPR 或刷新率变化后须重新 A/A。
3. 依次用 `git archive` 导出 `7b31313:packages/core_widgets/lib` 和 `a4139e25:packages/core_widgets/lib` 到各自隔离副本的 lib。复算早前结果时，只把后者改成相应报告里的候选版本。用相同的 `cases.dart`、`frames.dart` 和 `profile.dart` 从临时 `docs` 运行 `flutter build windows --profile --no-pub --target ../packages/benchmarks/test/src/cores/div/first_mount/profile.dart`。把每份完整的 `build/windows/x64/runner/Profile` 目录分别保存为 `old`、`new`，各写一个 `revision.txt`（内容为对应的短 SHA）。手工对照另用 `manual.dart` 编译，勿混用二进制。
4. 启动器创建临时桌面，不切换输入桌面。先启动无窗口 PowerShell 子进程核对所属桌面；实际 runner 入口再做一次核对。失败就退出，不退回原桌面。`-VerifyOnly` 只运行命令行探针。运行中可在输出目录创建 `<Series>.stop`，当前进程结束后不会再启动下一个。
5. 先 A/A，确认环境和样本数后再 A/B。下面只测两列，展示如何复跑；若有多份数据，每套必须使用不同的 Series。`-From` 只用来续跑尚未开始的进程对，脚本拒绝覆盖记录。

```powershell
$d = 'packages/benchmarks/test/src/cores/div/first_mount'
$cfg = @{
  Cases = @('size_shared', 'color_shared')
  Count = 12
  Output = $tmp
  Left = "$tmp/old"
  Affinity = 0x5500
  IdleBelow = 12
}
& "$d/native.ps1" @cfg -Series isolation -Right "$tmp/old" -VerifyOnly
& "$d/native.ps1" @cfg -Series oldCheck -Right "$tmp/old"
dart "$d/report.dart" "$tmp/oldCheck_" "$tmp/oldCheck.jsonl.gz"
& "$d/native.ps1" @cfg -Series compare -Right "$tmp/new"
dart "$d/report.dart" "$tmp/compare_" "$tmp/compare.jsonl.gz" "$tmp/oldCheck.jsonl.gz"
```

`-Semantics` 显式开启；`-FontWarm` 先用同一个 Text 预用字体。`-Mode manual` 只用 shared，两侧给同一手工构建。审核稿的首次使用核查用 `-Mode cold -Count 42`：每组三个独立进程，分别测旧 Div、新 Div、官方首帧；三个进程都只建立公共空壳、都不先挂一次同类节点。不把这一辅助核查混入 N=100 的结论。

## Web 单独跑

用临时 `docs/web`，将 SDK 的 `bin/cache/artifacts/material_fonts/roboto-regular.ttf` 以 Roboto 注册到临时 docs。用 `flutter build web --release --no-pub --no-web-resources-cdn`，目标换成 `profile_web.dart`。另用 `verify_web.dart` 做尺寸、状态优先级和跨 32 位掩码校验。

[profile_web.cjs](../profile_web.cjs) 与 [事件基准](../../event/profile_web.cjs) 共用一个本地资源拦截器。在临时目录安装 playwright-core，按原相对层级复制两个脚本，`EVENT_BROWSER` 指向 Chrome 可执行文件。每个样本单独执行 `node first_mount/profile_web.cjs <构建目录> <未使用的输出.jsonl>`，不连接用户浏览器。切换输入依旧用 `MOUNT_*` 环境变量，详见 [native.ps1](../native.ps1)。每个索引交替 `MOUNT_ORDER=normal/reverse`，批号加 `_L` 和 `_R`，用同一个进程对编号 `MOUNT_PROCESS`；左右执行先后按 LR/RL/RL/LR 循环。Web 与 Windows 数据不混算。

## 如何读结果

- 报告按场景、阶段、线程各一行 JSON。时间单位 µs，每个双值数组为 P50 / P95（超时数组为旧版 / 候选）。P50 取中位数，P95 用最近秩。原始帧进程对分组重采样 5,000 次，种子 20261227。`ci50`、`ci95` 是双侧 95% 区间，不是用单帧当独立实验。
- 回归分析用候选 / 旧版原始帧分位数，UI 上限 1.03 / 1.05。A/A 还须交换方向成立，且双方对是否处于帧预算内结论一致。候选未提供合格同配置 A/A 时看 `status`，不能拿 `beforeCalibration` 冒充通过。
- `calibrationInBudget` 固定 A/A 的预算结论，`baselineInBudget` 是当前批次旧版的结果。任一在预算内，都要检查新 P95 和区间上界；旧版超预算时还要检查批量相对回退和 `excessUs`。冷首用没有约定超预算的 raster 绝对增量上限，不自动放行。`missRate` 是超过当前刷新周期的该线程帧比例，不等于整机掉帧率。
- `flutter` 是候选进程内官方侧的原始 P50 / P95；`margin` 另用同轮 `Q(D−C) / Q(F−C)`，保留负样本。官方边际中位数低于空对照 MAD 的 10 倍、分母非正或重采样不可靠时不采信。`deltaPerRow` 是分位差除实际行数，不是单个控件的延迟分布。官方数据只用于定位，不作为合入线。
- 用新输出路径才会创建归档。复算一对归档：`dart report.dart compare.jsonl.gz - oldCheck.jsonl.gz`。不提供第三项只能看原始数值和诊断结果。复用声明的堆归档需加 `--heap`；逐行新建的堆探针有[独立复算脚本](HEAP.md)。
