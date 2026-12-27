# Windows Profile：原生 Listener 与事件分配

[独立入口](allocation.dart) · [改动前原始数据](allocation-before.jsonl.gz) · [延后建表后原始数据](allocation.jsonl.gz) · [复算](allocation_report.dart) · [独立吞吐计时](PROFILE.md)

**先看原生 Listener。** 十层都监听 Down 和 Up 的 `tap10`，每条序列 Listener 为 4,136 B。引擎把同坐标系短路径的去重改用已有名单，净堆增量从 4,344 降至 3,368 B（减少 22.5%）。只有在首次跨坐标系或第 17 个宿主加入时才建表。手势配置只触发一次叶子点击，Flutter 为 19,107 B、引擎为 9,891 B，不和原始组混算。

**百层 Move 要区分实际回调数。** 100 层全监听，每条 1 次 Down、64 次 Move、1 次 Up，每层都执行，引擎 6,600 份详情占 528,000 B，净增量 549,952 B。仅叶子监听仍命中 100 层，但只执行 66 次回调，详情占 5,280 B，净增量 18,672 B。两种路径的 Flutter Move 包装对象数相同，不能拿对象数代替回调数。两种减少字段的试验都没让本机 AOT 快照小于 80 B，未纳入代码。分配少不等于执行快，见[每笔 Move 时间](PROFILE.md)。

## 数据范围

- Windows x64、Flutter 3.50.3、Dart 3.14.3，两个独立 Profile 构建。改动前使用 `0bff859` 的引擎，改动后只改命中索引；两次都用本版分配入口。后续补的重复命中退场与重入点击坐标修复不在这次分配采样内；[Windows](PROFILE.md) 和 [Chrome](WEB.md) 的独立计时包含这两项修复。旧的 `ed182c7` / `fcbb0be` 分配对照与配套脚本保留在 `0bff859` 的同一路径。
- 每个构建 5 轮 × 29 条轨迹 × 2 种声明 × 2 侧。改动前 580 组，因 GC 重采 12 次，改动后 580 组，因 GC 重采 12 次。每个进程按轮次轮转轨迹，奇数轮反序并交换两侧。短序列每窗 48 条，十层点击 12 条，连续输入 3 条，百层 1 条，所有连续输入含 64 次稳定更新。
- 使用与计时相同的[生产 binding 和输入](workload.dart)。挂树、建轨迹、预热、解析和[逐条业务核验](targets.dart)在窗外。窗内包括完整起手、更新、终态和虚拟计时器排空；普通鼠标每笔 Add/Remove 都计入，`mouseConnected` 在真实预热前连接一次，全部重采结束后移除。不能把分配窗口等同于吞吐计时的 sync 或 update。
- [独立进程](../first_mount/observer.dart)在同一 isolate 取请求 GC 后的 B、投递后未请求 GC 的 M、再请求 GC 后的 L。两端必须观察到回收，中间出现 GC 则整对重采，最多 3 次。归档含丢弃配对的六个 GC 计数。空驱动只把投递替换为空函数。
- **每条完整序列的净堆增量估计（B），不是存活堆或精确累计分配。** 各轮分别算 `[(M−B)实际 − (M−B)空驱动] / 序列数`，再取五轮中位数。负差不截断，字节取整，比值用未舍入值。total / classes 四列为 M−B、L−B 的实例数与字节数。按名称合并的类表只列实例数变化的类，总量包含所有类。

## 延后建表后的结果

左两列是同一轨迹下的原始输入，右两列是完整配置。比值为引擎 / 对应 Flutter。右侧 `pinch`、`rotation`、`twoPan` 的起手帧与三种拖动 Cancel 的终态不等义；从 `cancel` 开始均为原始能力，并非 GestureDetector 识别。它们只作诊断，不计手势胜场。

| 轨迹 | Listener | 引擎原始 | 原始比 | Flutter | 引擎 | 配置比 |
|---|---:|---:|---:|---:|---:|---:|
| tap | 2184 | 1192 | 0.546 | 5064 | 1880 | 0.371 |
| tapPhases | 2184 | 1192 | 0.546 | 5160 | 2072 | 0.402 |
| mouseTap | 10558 | 9358 | 0.886 | 13550 | 9629 | 0.711 |
| mouseConnected | 2184 | 1320 | 0.604 | 5033 | 1560 | 0.310 |
| secondary | 10558 | 9389 | 0.889 | 13386 | 9374 | 0.700 |
| tap10 | 4136 | 3368 | 0.814 | 19107 | 9891 | 0.518 |
| tapExit | 4056 | 1960 | 0.483 | 7336 | 2456 | 0.335 |
| doubleTap | 4368 | 2384 | 0.546 | 11424 | 4912 | 0.430 |
| longPress | 2184 | 1192 | 0.546 | 6904 | 2424 | 0.351 |
| horizontal | 55184 | 13685 | 0.248 | 123760 | 27029 | 0.218 |
| vertical | 54747 | 13632 | 0.249 | 123653 | 26976 | 0.218 |
| tapDrag | 55237 | 13685 | 0.248 | 130752 | 30720 | 0.235 |
| pan | 55237 | 13685 | 0.248 | 121141 | 26997 | 0.223 |
| pinch | 57381 | 22448 | 0.391 | 220597 | 48464 | 0.220 |
| rotation | 56944 | 22448 | 0.394 | 220528 | 48464 | 0.220 |
| twoPan | 57435 | 22501 | 0.392 | 218864 | 52875 | 0.242 |
| horizontalCancel | 55237 | 13605 | 0.246 | 123760 | 20933 | 0.169 |
| verticalCancel | 55184 | 13552 | 0.246 | 123600 | 20880 | 0.169 |
| panCancel | 55237 | 13605 | 0.246 | 121632 | 20933 | 0.172 |
| cancel | 2184 | 1112 | 0.509 | 2153 | 1112 | 0.516 |
| raw | 53931 | 13493 | 0.250 | 54421 | 13003 | 0.239 |
| raw10 | 102453 | 61749 | 0.603 | 102453 | 61749 | 0.603 |
| raw100 | 580848 | 549952 | 0.947 | 580848 | 549952 | 0.947 |
| rawLeaf10 | 102453 | 14005 | 0.137 | 102453 | 14005 | 0.137 |
| rawLeaf100 | 582320 | 18672 | 0.032 | 582320 | 18672 | 0.032 |
| panZoom | 57493 | 17589 | 0.306 | 57493 | 17589 | 0.306 |
| hover | 180048 | 153035 | 0.850 | 190208 | 153771 | 0.808 |
| wheel | 92107 | 58352 | 0.634 | 91616 | 58843 | 0.642 |
| wheelConsumed | 95179 | 55771 | 0.586 | 95179 | 55664 | 0.585 |

| 原始轨迹 | 侧 | 每条字节范围 | 详情或 Move 包装类 | 个数 | 字节 |
|---|---|---:|---|---:|---:|
| raw | flutter | 53931–54421 | `_TransformedPointerMoveEvent` | 192 | 9216 |
| raw | engine | 13003–13493 | `PointerEventDetails` | 66 | 5280 |
| raw10 | flutter | 101963–102453 | `_TransformedPointerMoveEvent` | 768 | 36864 |
| raw10 | engine | 61259–61749 | `PointerEventDetails` | 660 | 52800 |
| raw100 | flutter | 580848–582320 | `_TransformedPointerMoveEvent` | 6528 | 313344 |
| raw100 | engine | 548480–550112 | `PointerEventDetails` | 6600 | 528000 |
| rawLeaf100 | flutter | 580848–582320 | `_TransformedPointerMoveEvent` | 6528 | 313344 |
| rawLeaf100 | engine | 17200–18672 | `PointerEventDetails` | 66 | 5280 |

## 复算与复跑

在仓库根目录复算，无需启动 Flutter：

```powershell
$bench = 'packages/benchmarks/test/src/cores/div/event'
dart "$bench/allocation_report.dart" "$bench/allocation-before.jsonl.gz"
dart "$bench/allocation_report.dart" "$bench/allocation.jsonl.gz"
```

重新采样先按 [Windows 准备步骤](PROFILE.md#复算与重跑)执行到设置完 `$app` 和 `$cases`，保持同一 PowerShell 7 终端。下例使用当前工作区源码与新的输出前缀。历史复现需为 `$core` 分别指定对应版本的源码副本，基准入口和 SDK 保持一致。VM 服务使用本机回环，地址仅经管道传递。

```powershell
$env:FLUTTER_ROOT = (Resolve-Path (Join-Path (Split-Path (Get-Command flutter).Source) '..')).Path
$env:EVENT_OBSERVER = (Resolve-Path "$bench/../first_mount/observer.dart").Path
Copy-Item -LiteralPath "$bench/allocation.dart" -Destination "$win/lib/allocation.dart"
Push-Location $win
try {
  flutter build windows --profile --no-pub -t lib/allocation.dart
  if ($LASTEXITCODE) { throw 'build' }
} finally { Pop-Location }
foreach ($i in 0..4) {
  $order = @(0..28 | ForEach-Object { $cases[($_ + 7 * $i) % 29] })
  if ($i % 2) { [array]::Reverse($order) }
  $env:EVENT_CASES = $order -join ','
  $pair = if ($i % 2) { 'engine','flutter' } else { 'flutter','engine' }
  foreach ($base in 'listener','gesture') {
    $env:EVENT_BASELINE = $base
    foreach ($mode in $pair) {
      $env:EVENT_MODE = $mode
      $env:EVENT_OUTPUT = "$temp/heap$i-$mode-$base.jsonl"
      $p = Start-Process -FilePath "$app/example.exe" -WorkingDirectory $app -WindowStyle Hidden -PassThru -Wait
      if ($p.ExitCode) { throw "失败：$env:EVENT_OUTPUT" }
    }
  }
}
dart "$bench/allocation_report.dart" "$temp/heap" "$temp/heap.jsonl.gz"
```
