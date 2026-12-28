# Div.of 与虚拟列表首次挂载

> 下文的数量和时间对应采样时的版本。现在由 [DivElement](../../../../../../core_widgets/lib/src/cores/div/element/inheritance.dart) 持有变量读者和逻辑子节点，物理 RenderObject 的父链不再用于样式继承。

[虚拟列表](virtual_mount_test.dart) · [重复读取](div_get_var_test.dart) · [传播和存活堆](propagation_test.dart) · [上轮宽表实验](PROPAGATION.md)

## 先看业务

在 `a88a63b` 排除测试、生成代码和基准后，仓库中显式的 `vars:` 只有三个 Dart 文件、四处写入。这里统计的是源码预设，不是外部应用的运行时分布。

| 声明 | 同一位置有效的键数 |
|---|---|
| 没有继承变量的裸 Div | 0 |
| [Material2Root](../../../../../../material2_ui/lib/src/app/root.dart) 的 `TokenExt.lightColors` | 7 个基础色 + 6 个 ThemeType = 13。暗色覆盖 5 个同名键，仍是 13。 |
| [Card 指定背景](../../../../../../material2_ui/lib/src/components/basic/card.dart)、[移动菜单子页](../../../../../../core_widgets/lib/src/cores/menu/mobile/interaction.dart) | 各自可增加 1 键；同名覆盖不会继续增长。 |
| [根主题测试](../../../../../../material2_ui/test/src/app/root_test.dart) | 同一层补充文字和背景两键，13 + 2 = 15。 |

[示例](../../../../../../../example/lib/main.dart) 使用默认根。以 **0 / 13 / 13+1** 为常用规模，**30 / 50** 为余量，宽表只做压力回归。没有固定上限。注入数量不等于订阅数量：单个读者首次读一键才有变量源，读第二个不同键时才需补充集合；同一宿主出现第二个读者才升级为多读者索引。索引内的 30 位是活跃订阅键的快路径，不是变量表容量。

## 方法

Windows x64，无头 flutter_tester，Flutter 3.50.3 / Dart 3.14.3，Debug/JIT，语义关闭，单并发。400 × 600、DPR 1、行高 60、缓存 0，使用项目自己的 `Scroll.sliver` 和 `SliverList.builder`。每轮重新挂 10,000 项列表，首屏包含根和滚动容器的创建；随后 `jumpTo(600)` 并泵一帧，包含旧行退场。计时覆盖 Widget 构建、布局和绘制，不含预制父样式、校验及最终卸载。两帧分别在行 `createRenderObject` 实测新建 10 个 RenderDiv。用 Symbol 和 int 模拟宽度，不渲染整套 Material2 卡片、图片或文字。

每个场景先预热 4 轮，再取 15 轮 P50；逐轮交替顺序，另起进程反转初始顺序。这里的“首挂”指每轮新树，不是应用冷启动。不同进程的空树基线也在变化，不把跨进程时间比当作稳定提速或设备帧率。

## 实际工作量

1. [StyleContext](../../../../../../core_widgets/lib/src/cores/div/style/context.dart) 从包装类改为扩展类型。只调用 `Div.of` 不分配包装对象、不登记依赖；Debug 仍有断言查找，`maybeOf` 在所有构建下都要查有无祖先。静态 getter 和扩展不变；运行时是原 context，不支持通过 dynamic 调用样式 API，也不能靠类型检查判断有无宿主。
2. 当时的首次 getVar 复用 InheritedElement 做退订登记。现在[查找祖先](../../../../../../core_widgets/lib/src/cores/div/element/inheritance.dart)与[离树退订](../../../../../../core_widgets/lib/src/cores/div/style/internal/state/build_lifetime.dart)已经分开，以下历史数据不代表新路径。
3. [空节点提交](../../../../../../core_widgets/lib/src/cores/div/element/style.dart) 照常更新快照、通知已有读者，没有后代才跳过变量遍历。现行实现只沿 Element 树中登记的 Div 子节点传播；手工 RenderDiv 不自动继承。非空主题下，首屏发起的变量遍历 **13 → 0**（含根及滚动容器内部节点），滚入 **10 → 0**；这是遍历入口次数，并非少重建了 13 个组件。
4. [变量合并](../../../../../../core_widgets/lib/src/cores/div/style/engin/inherited_vars.dart)：无局部声明直接复用父快照；父表为空直接用声明表。父表超过 8 键且本层只写一个不同的键时，复用已有的一层覆盖机制。首个实际合并者按普通 Map 键语义规范化一次基表；后续兄弟共享，覆盖层合计超过 8 键时压平。宽表多键覆盖和纯继承差异缓存的 64 键阈值不变。8 是覆盖层容量，不是测得的最佳业务分界。

下表每格为首屏 / 滚入，10 个新行宿主各含一个 Builder。变量源数与读取键数分开统计：十键组仍有 100 个逻辑订阅，并非只记了 10 个键。所有组逐键整表比较、多读者索引创建均为 0。

| 行为 | 新建变量源 | 改前复制父表项 | 改后复制父表项 |
|---|---:|---:|---:|
| 无变量、纯继承或每行只调 10 次 of | 0 / 0 | 0 / 0 | 0 / 0 |
| 每行读 1 或 10 个不同键 | 10 / 10 | 0 / 0 | 0 / 0 |
| 父表 13 键，逐行加 1 键 | 10 / 10 | 130 / 130 | 13 / 0 |
| 父表 30 键，逐行加 1 键 | 10 / 10 | 300 / 300 | 30 / 0 |
| 父表 50 键，逐行加 1 键 | 10 / 10 | 500 / 500 | 50 / 0 |

## 时间：未证实普遍提速

最终策略的六场景对照，单位 ms。区间是正反两次进程的 P50 范围，不是置信区间。空主题列每次都重新跑，显示进程间噪声；局部列含新建行样式、合并与读局部值，不能把全部差额归给 Map。

| 父键 | 帧 | 空主题 | 纯继承 | 仅 of × 10 | 读 1 键 | 读 10 键 | 局部加 1 键 |
|---|---|---|---|---|---|---|---|
| 13 | 首屏 | 3.873–4.334 | 3.744–4.307 | 3.891–4.343 | 4.433–4.642 | 4.428–4.798 | 4.877–4.958 |
| 13 | 滚入 | 2.771–2.971 | 2.816–2.912 | 2.678–3.290 | 2.833–3.222 | 3.364–3.553 | 3.271–3.828 |
| 30 | 首屏 | 4.001–4.165 | 3.914–4.111 | 3.959–4.367 | 4.394–4.493 | 4.378–5.249 | 4.870–5.573 |
| 30 | 滚入 | 2.892–3.103 | 2.902–2.967 | 2.833–2.892 | 3.015–3.173 | 3.465–3.496 | 3.401–4.080 |
| 50 | 首屏 | 3.997–4.495 | 4.219–4.500 | 3.981–4.380 | 4.406–4.439 | 4.463–4.551 | 4.683–4.943 |
| 50 | 滚入 | 2.901–3.070 | 2.967–2.994 | 2.871–3.029 | 3.083–3.164 | 3.168–3.310 | 3.403–3.453 |

- **13 → 50 个父键**：只继承时没有复制或逐键比较，滚入 P50 为 2.816–2.912 → 2.967–2.994 ms，未出现随父表宽度成比例增长的工作。注入更多键仍占根表内存，更新、合并不是免费操作。
- **混读复测**：用相同的轻量 of，单独对比整表合并与共享。每行新增并读 1 个局部键、再读 9 个继承键。13 键首屏两轮 4.942 → 5.071、6.167 → 4.521 ms；50 键 5.139 → 4.413、6.112 → 4.374 ms。50 键的空主题对照也从 3.860 → 3.659、4.915 → 3.817 ms。共享会给未命中的局部查找增加一次回退，只有一处覆盖时也没有兄弟分摊基表；保留它是为了降低反复挂载时的复制和留存，不是承诺首帧加速。
- **已订阅后的重复读取**：同一 context 每批 10,000 次、保留 21 批。每次 `Div.of(context).getVar` 的 P50 由 1,063–1,093 变成 1,007–1,191 µs，提前取视图再读由 773–787 变成 793–897 µs。Debug 断言还在，不能证明稳定加速，也不能假设旧版 AOT 一定分配了所有包装对象。
- **更新不是挂载**：100 个独立宿主各覆盖 1 键，每人读 10 键。一次正序传播复测，改首键时，13 键的 setter P50 为 90 → 122 µs，50 键为 142 → 116 µs；50 键全命中的整帧为 1,145 → 1,465 µs。共享带来权衡，不追加首键预测、全键预索引或全树预订阅。

## 内存：独立常驻树，不是单屏堆

用 VM Service 在同一批 500 个常驻子宿主上切换纯继承与各覆盖 1 个已有键；每人订阅 10 键，行样式两侧均已预留。每组单进程单次 GC 后的 Dart 堆差值（patched − control），不是累计分配量、进程 RSS 或每行精确大小。恢复后仍比 control 高约 59–83 KiB，含缓存和测量噪声。不可把这个规模直接套给 10 行可见的列表。

| 父表 | 整表合并 | 单键共享 | 新增存活堆减少 |
|---|---:|---:|---:|
| 13 | 300.9 KiB | 213.9 KiB | 29% |
| 30 | 521.0 KiB | 224.5 KiB | 57% |
| 50 | 895.7 KiB | 225.3 KiB | 75% |

## 复现与记录

[40 组进程摘要](virtual_mount_results.jsonl) 每行一个进程。阶段 `before` = 38798ac（观察探针 + 原路径），`flat` = 9e38d79（轻量 of、空遍历短路、单键仍整表合并），`shared` = a88a63b 的运行时实现。以下分批测量，不能混为同一轮：

- `mount` 六场景，`mixed` 增加 `localTen` 后在隔离副本复测。P50 单位 µs，数组为 [首屏, 滚入]。`empty` 始终零键，width 指本轮其余场景的父表宽度。结构数据逐样本断言；复测旧版时使用该版的复制预算，不要套用新版预算。
- `update` 数组为 [setter, 完整帧]；`reads` 为每 10,000 次 P50；`heap` 为字节。每个场景用独立命令，避免 VM Service 污染耗时。同一次测量两端都由同一版本的测试入口和负载驱动。
- 隔离副本需包含根目录 test（选区基准引用共享夹具）和三个包。排除并行重构期间遇到重名导入的编译失败，以及隔离副本第一次冷编译超时；在同一提交的干净副本完成混读和更新两侧复测。

最终回归在隔离副本执行，改动的 Dart 文件与 `a88a63b` 一致。core_widgets 2,659 项、material2_ui 126 项、benchmarks 23 项、根工程 633 项通过。全量套件只验回归，不把并发运行时的计时并入上表。下一步若要判断是否影响掉帧，应在目标设备上用真实卡片、默认缓存和惯性滚动跑 Profile，分别看构建时间、光栅时间及 GC。

在 `packages/benchmarks` 打开 PowerShell，先完成 `flutter pub get`。示例只测当前版本，不在开发分支切换版本：

```powershell
$path = 'test/src/cores/div/get_var'
$opts = @('test','--no-pub','--no-test-assets','--concurrency=1','-r','expanded')
$oldCase, $oldN, $oldMode, $oldWidth = $env:VAR_CASE, $env:VAR_N, $env:VAR_MODE, $env:VAR_WIDTH
try {
  foreach ($width in 13,30,50) {
    $env:VAR_WIDTH = "$width"
    foreach ($mode in 'default','reverse') {
      $env:VAR_MODE = $mode
      flutter @opts "$path/virtual_mount_test.dart"
    }
    $env:VAR_MODE = 'default'
    $env:VAR_N = '500'
    $env:VAR_CASE = 'heapPropagation'
    flutter @opts --enable-vmservice "$path/propagation_test.dart"
    if ($width -ne 30) {
      $env:VAR_N = '100'
      $env:VAR_CASE = 'propagation'
      flutter @opts "$path/propagation_test.dart"
    }
  }
  $env:VAR_N = '100'
  $env:VAR_CASE = 'reads'
  foreach ($mode in 'default','reverse') {
    $env:VAR_MODE = $mode
    flutter @opts "$path/div_get_var_test.dart"
  }
} finally {
  $env:VAR_CASE, $env:VAR_N, $env:VAR_MODE, $env:VAR_WIDTH = $oldCase, $oldN, $oldMode, $oldWidth
}
```
