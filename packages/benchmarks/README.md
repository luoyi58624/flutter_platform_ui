# Flutter Platform UI 性能基准

这是独立的 Flutter 测试包。性能测试放在这里，普通功能、缓存语义和资源生命周期等回归测试跟随各自源码。文档对照通过[测试入口](../../docs/test/benchmarks.dart)复用实际示例，不加载完整的示例目录。

## 运行

在仓库根目录打开一个新的 PowerShell，执行：

```powershell
cd packages/benchmarks
flutter pub get
dart analyze .
flutter test --no-pub --concurrency=1 -r expanded
```

这样会串行执行所有测试文件的默认场景。计时使用真实 Widget 和 RenderObject，构建数、布局数、标记次数等可重复的工作量作为断言；不要用 Debug/JIT 单次墙钟时间作为设备帧率或 CI 门槛。

| 场景 | 测试入口 |
|---|---|
| 文档同款 · Div 挂载、List 和 Grid 滚动 | [直接运行页面示例](test/src/cores/docs_performance_test.dart) · [读数说明](#docs-performance) |
| Flutter 官方与 Div：点击、拖动、双指、原始指针、鼠标与触控板调度 | [dispatch_test.dart](test/src/cores/div/event/dispatch_test.dart) · [Windows Profile 实测](test/src/cores/div/event/PROFILE.md) · [Debug 复现](test/src/cores/div/event/README.md) |
| Div 变量读取、更新、挂载、堆增量 | [div_get_var_test.dart](test/src/cores/div/get_var/div_get_var_test.dart) · [与 Flutter 官方 API 的重复读取对照](test/src/cores/div/get_var/READS.md) |
| 最近的 DivElement：逐层查找与 Scope 注入，1～100 层 | [lookup_test.dart](test/src/cores/div/get_var/lookup_test.dart) · [Release / Debug 实测](test/src/cores/div/get_var/LOOKUP.md) |
| DivElement 直接继承前后：真实挂载、改宽、变量传播和读取 | [bench_test.dart](test/src/cores/div/inheritance/bench_test.dart) · [两版 Release 对照](test/src/cores/div/inheritance/README.md) |
| Div 虚拟列表首屏与滚入新行（默认 13 键，`VAR_WIDTH` 可改为 30、50） | [virtual_mount_test.dart](test/src/cores/div/get_var/virtual_mount_test.dart) · [业务规模、单键覆盖与实测](test/src/cores/div/get_var/VIRTUAL_MOUNT.md) |
| Div 多宿主变量传播、局部覆盖与堆增量 | [propagation_test.dart](test/src/cores/div/get_var/propagation_test.dart) · [优化对照与复现](test/src/cores/div/get_var/PROPAGATION.md) |
| Div 与 InheritedWidget、InheritedModel 同树对照 | [injection_test.dart](test/src/cores/div/get_var/injection_test.dart) |
| Div 批量挂载分配、空视图基线 | [mount_allocation_test.dart](test/src/cores/div/mount_allocation_test.dart) |
| EmptyWidget → 100 行，第一次切换，不预热 | [toggle_test.dart](test/src/cores/div/first_mount/toggle_test.dart) |
| 最小 Div 首挂、官方空盒对照、分阶段堆直方图 | [first_mount_test.dart](test/src/cores/div/first_mount/first_mount_test.dart) · [测量报告、原型与复现命令](test/src/cores/div/first_mount/README.md) |
| 样式首挂级联与深链传播 | [cascade_work_test.dart](test/src/cores/div/style/cascade/cascade_work_test.dart) |
| 连续换字与选区覆盖层绘制 | [text_work_test.dart](test/src/cores/div/text/text_work_test.dart) |
| 虚拟滚动 · 单指上滑与下滑（每帧 12 / 48 px） | [Windows Profile 基线与复测](test/src/cores/scroll/virtual/README.md) · [工作量回归](test/src/cores/scroll/virtual/swipe_test.dart) |
| 平滑滚轮 · 静止鼠标下的列表、四列表格悬停 | [Windows Profile 前后对照](test/src/cores/scroll/wheel/README.md) · [悬停求值次数](test/src/cores/scroll/wheel/hover_test.dart) |
| 列表、网格 builder 与原生 Sliver 对照 | [builder_performance_test.dart](test/src/cores/scroll/sliver/internal/builder_performance_test.dart) |
| 长文选区查找、聚合、范围通知 | [perf_guard_test.dart](test/src/cores/selection/docs/perf_guard_test.dart) |
| Windows 跨行拖选绘制次数 | [overlay_contract_test.dart](test/src/cores/selection/core/overlay_contract_test.dart) |

## 对照 docs 实测结果 <a id="docs-performance"></a>

评估文档里的 [Div](../../docs/lib/examples/div/performance.dart) 和 [Scroll](../../docs/lib/examples/scroll/performance.dart) 时，优先在 `packages/benchmarks` 目录运行这组。测试按预览尺寸挂载原组件，点击同一个 **Run**，直接读取页面结果表，不另写计时或滚动循环。

```powershell
flutter test --no-pub --concurrency=1 -r expanded test/src/cores/docs_performance_test.dart
```

- `DOCS_DIV`：100 行 SizedBox、ColoredBox、Text 和 Button 的 Flutter / Div 耗时及差值。计入组件构造，区别于下方预先建好组件的开关测试。
- `DOCS_SCROLL_List`、`DOCS_SCROLL_Grid`：每侧预热 12 帧、采集 96 帧。用示例的原始微秒样本核对表中的 Min、Avg、Max，另外报告 P95。此处每帧调用 `jumpTo` 前进 12 个逻辑像素，区别于 [Profile 手势回放](test/src/cores/scroll/virtual/README.md)。
- `peakFrame` 从第一个正式样本算起，编号从 1 开始。`peakAdded`、`peakRemoved` 是最慢帧新增、移出的直接子节点数，`bothFrames` 是同时增删的帧数。子节点在每帧停表后统计。

示例、负载和计时起止与 docs 一致，但本地 Flutter 测试器与浏览器的字体、运行模式和计时精度不同。比较优化前后时请固定运行环境；要核对网页上的毫秒数，请在同一浏览器里重跑对应示例。

## 单独运行

默认套件不会穷举参数组合，也不开 VM Service。getVar 各入口共用环境变量，但可选值不同；指定参数时只跑对应文件。以下命令均在本包目录执行。

首次切换默认测 100 个 `SizedBox`。每个目标独立启动一次，先显示 `EmptyWidget`，只计打开开关到完整一次 `pump` 返回。声明已预建，`ColoredBox` 组为 `SizedBox → ColoredBox`。输出是单次整批耗时（µs），不是多轮平均值。

```powershell
$previous = $env:MOUNT_TARGET
try {
  foreach ($target in 'SizedBox', 'DivSize', 'ColoredBox', 'DivColor', 'Text', 'DivText') {
    $env:MOUNT_TARGET = $target
    flutter test --no-pub -r expanded test/src/cores/div/first_mount/toggle_test.dart
    if ($LASTEXITCODE) { break }
  }
} finally {
  $env:MOUNT_TARGET = $previous
}
```

```powershell
# 只测滚动
flutter test --no-pub --concurrency=1 -r expanded test/src/cores/scroll

# 100 个组件 × 每人读取 10 个键，先计时，再独立启动 VM Service 测堆
$oldCase, $oldN, $oldMode = $env:VAR_CASE, $env:VAR_N, $env:VAR_MODE
try {
  $env:VAR_N = '100'
  $env:VAR_MODE = 'default'
  $env:VAR_CASE = 'matrix'
  flutter test --no-pub --concurrency=1 -r expanded test/src/cores/div/get_var/div_get_var_test.dart
  $env:VAR_CASE = 'heapMatrix'
  flutter test --no-pub --concurrency=1 -r expanded --enable-vmservice test/src/cores/div/get_var/div_get_var_test.dart
} finally {
  $env:VAR_CASE, $env:VAR_N, $env:VAR_MODE = $oldCase, $oldN, $oldMode
}
```

[现行索引与官方注入对照](test/src/cores/div/get_var/INDEX.md) · [分组记录](test/src/cores/div/get_var/index_results.jsonl) · [历史基线及其他参数](test/src/cores/div/get_var/README.md)

## 浏览器对照（手动）

[CSS 变量离线探针](test/src/cores/div/get_var/browser/probe.html)用 100 个叶子对照样式解析次数与实际背景变化数，不由 `flutter test` 启动。见[源码分析与复现命令](../../docs/plans/div-css-var/README.md)、[Chrome 结果](test/src/cores/div/get_var/browser/summary.json)和 [Trace 解析器](test/src/cores/div/get_var/browser/read_trace.ps1)。浏览器解析计数与 Flutter 构建次数不是同一个指标。

## 新增基准

- 测试文件按被测模块放在 `test/src/...`，结尾用 `_test.dart`。同一模块需要多份入口和数据时可再建一层场景目录，例如 `div/get_var/`。
- 优先通过被测包的公开入口搭建场景。跨包测试探针和宿主通过 [test/support](test/support/) 复用，不直接导入其他包的 `lib/src`，也不要导入其他测试文件的 `main`。
- 预热、计时、断言分开；对照组保持输入、组件规模和缓存条件一致。堆采样与计时分进程执行，报告中注明环境、样本量和局限。
