# 样式拆分后，空闲节点还留下什么？

> 以下保留指定提交的堆采样，不是当前每节点大小。现行[采集](../first_mount_test.dart)和[校验](../report.dart)要求组件行各有一个 DivElement 与一个 `_DivBox`，不得再多分配一只手工 RenderDiv。旧记录使用当时的类型名和报告器，不能直接当成本版样本。

## 每行新建声明：先分配字段表，还是用到再分配？

这里比的是 `965e3b78`（Base）与 `a4139e25`（Stream），两边都是 Div。每批 100 个节点，不在上次的复用结果上做加减，也没有用堆观测时间当性能数据。[24 个进程的样本](heap_fresh.jsonl.gz)保留了各类型的计数和字节数。

| 输入 | GC 后单行堆净增 B，前 → 后 | GC 后对象数差 | GC 后字节差 | GC 前对象数差 | GC 前字节差 |
|---|---:|---:|---:|---:|---:|
| 宽高 · 等值 | 4277.44 → 4086.08 | −4.255 | −175.36 | −4.755 | −213.60 |
| 宽高 + 背景 · 异值 | 3936.80 → 3775.52 | −4.785 | −161.12 | −3.51 | −114.16 |
| 文字 · 等值 | 5915.36 → 5808.00 | −2.785 | −109.76 | −2.27 | −95.36 |

- 各场景 4 对独立进程，顺序 AB、BA、BA、AB。第二列分别取中位数；其余列按每对先求 Stream − Base，再取中位数，最后除以 100。**配对差的中位数不一定等于两侧中位数之差。** GC 前净增是分配代理，GC 后是挂着节点时的留存，都是包含框架开销的 Dart 堆净变化，不是对象自身大小或 Profile 结论。
- 每行留存的 `_Record` 数量依次从 2 → 0、3 → 0、5 → 4；`_GrowableList` 各少 1 个。新路径在 GC 前多 1 个临时 `_Closure`（48 B），GC 后未多留。`StyleSpec` 仍是每行 1 个（Debug 下 48 B），省掉的是字段表，不是整个解析对象。
- 首次挂载检查后，用弱引用记录 100 对 `Style` / `StyleSpec`，卸载并请求 GC，存活对数为 0。再挂载、跟踪、卸载 20 批，最后请求两次 GC，24 个进程各自的 2,100 对均无存活。这只能说明被跟踪对象在这些样本中可回收。它检查的正是 `StyleSpec` 现在引用原声明后，弱缓存会不会反过来保活键。

**复核方式。** 独立 Flutter Debug JIT 探针复用 [MountCase.batch](../cases.dart) 和 [VM 观察器](../observer.dart)，关闭语义，1066 × 864、DPR 1。`Directionality → DefaultTextStyle → Align → ValueListenableBuilder` 下切换 `EmptyWidget` 与 `Wrap`。先挂卸 5 批，使编译与观察器初始化不落入堆差窗口。这不是 UI 计时。以 GC 后空树为基线，在观测窗口内新建整批 Widget 和声明并 pump，先取 GC 前快照，再请求 GC 取留存，之后才为这些对象创建弱引用。每次均核对 100 次求值、100 次结果构建、100 次布局，`DivElement`、`RenderDiv`、`Style`、`StyleSpec` 各新增且留存 100 个。24 次窗口内无 GC，也没有重试。

归档每行是自定义 JSON，不是 `report.dart --heap` 的输入。以 `pair`（场景）、`mode` 和 `index` 配对；`total` 和 `classes[类型]` 的顺序均为 `[GC 前对象净增, GC 前字节净增, GC 后对象净增, GC 后字节净增]`。`prior` 和 `remaining` 是两个弱引用检查点。较早[7 次探路](heap_fresh_probe.jsonl.gz)把 20 轮卸载放在测量前，6 次窗口内发生 GC；整组保留、全部不计入上表。

<details>
<summary>在本目录复算配对差（PowerShell 7）</summary>

输出按原始数组排列：先是 GC 前的对象数与字节差，再是 GC 后的对象数与字节差。对象数差是整批差值按行分摊。

```powershell
$path = (Resolve-Path 'heap_fresh.jsonl.gz').ProviderPath
$gz = [IO.Compression.GZipStream]::new([IO.File]::OpenRead($path), [IO.Compression.CompressionMode]::Decompress)
$reader = [IO.StreamReader]::new($gz)
try { $rows = ($reader.ReadToEnd().Trim() -split '\r?\n') | ConvertFrom-Json } finally { $reader.Dispose() }
$rows | Group-Object pair | ForEach-Object {
    $name = $_.Name
    $pairs = $_.Group | Group-Object index
    if ($pairs.Count -ne 4) { throw "缺失 $name 进程对" }
    $median = foreach ($i in 0..3) {
        $delta = @($pairs | ForEach-Object {
            $a = @($_.Group | Where-Object side -eq Base)
            $b = @($_.Group | Where-Object side -eq Stream)
            if ($a.Count -ne 1 -or $b.Count -ne 1) { throw "配对错误" }
            $b[0].total[$i] - $a[0].total[$i]
        } | Sort-Object)
        ($delta[1] + $delta[2]) / 2 / 100
    }
    "$name  $median"
}
```

</details>

## 实例版 `0d76aedf`：100 个节点

[逐类原始样本](heap_instance.jsonl.gz) · [测量](../first_mount_test.dart) · [进程外读堆](../observer.dart) · [复算](../report.dart)

`7b31313` → `0d76aedf`，Windows x64，Flutter 3.50.3 / Dart 3.14.3，Debug JIT，断言开、语义更新关。每次挂 100 个新节点，复用同一个声明。每个场景 6 对独立进程，三个场景共 36 个进程。每格是每行 **对象数 / 字节**。差值先在进程对内相减，再取中位数，所以不一定等于左右两列中位数相减。

**GC 后仍在树上的增量：**

| 场景 | 旧 Div | 当前 Div | 当前 − 旧 | Flutter | 当前 − Flutter |
|---|---:|---:|---:|---:|---:|
| sized | 32.34 / 2933.2 | 27.71 / 2548.4 | -5.69 / -399.36 | 22.7 / 1942.24 | 5.01 / 606.16 |
| color | 34.29 / 2874.24 | 27.13 / 2464.32 | -8.44 / -480.08 | 48.67 / 3926.32 | -21.3 / -1428.64 |
| text | 66.26 / 5083.6 | 62.07 / 4926.24 | -2.6 / -146.64 | 67.16 / 4879.12 | -3.12 / 116.32 |

**刚挂载、再次 GC 前的净新增近似：**

| 场景 | 旧 Div | 当前 Div | 当前 − 旧 | Flutter | 当前 − Flutter |
|---|---:|---:|---:|---:|---:|
| sized | 325.09 / 12999.28 | 192.51 / 8937.36 | -132.77 / -4061.92 | 197.32 / 8790.48 | -5 / 129.6 |
| color | 330.83 / 13171.6 | 208.93 / 9067.6 | -121.21 / -4022 | 353.2 / 15717.36 | -143.93 / -6643.92 |
| text | 496.55 / 20980.4 | 506 / 20847.28 | 9.46 / -77.12 | 429.45 / 19011.28 | 76.75 / 1733.04 |

- 宽高组相对 SizedBox 仍多留约 606 B / 5 个对象，超过原稿观察线。背景组与两层官方节点相比留存较少；文字组的挂载对象数比旧版多约 9.46 个 / 行，未见同方向的留存增长。这里只能说明本次采样的净增量，不是 AOT 堆、原生段落内存或帧耗时。
- 每份当前 Div 样本都新增 100 个 RenderDiv、100 个 DivElement，并实际布局 100 次。挂载和留存两组直方图中 StyleEngin、EventEngin 的净增量均为 0。复用声明的编译与首份快照发生在测量区间之前，不代表首次解析免费。下文列出的 10 组重点类型的四列读数与本批相同。
- 复算：`dart ../report.dart --heap heap_instance.jsonl.gz`。下文复跑步骤中将候选替换成 `0d76aedf`，只跑 `sized,color,text`，N 取 100。两侧的测量入口、场景和观察器逐文件核对。B→M 发生 GC 的区间有 15 个（2 / 7 / 6），记录在 `excluded`，均按原规则在进程内重新挂载。单个测试进程最长 6.039 秒，无超时。

## 历史对照：32 / 64 / 128 个节点

[逐类原始样本](heap.jsonl.gz) · [测量](../first_mount_test.dart) · [进程外读堆](../observer.dart) · [复算](../report.dart)

`7b31313` → `04e764dc`。Windows x64，Flutter 3.50.3 / Dart 3.14.3，Debug JIT，断言开，语义更新关。**这是 Dart 堆的增量，不是 AOT 内存、原生段落占用、累计分配量或帧耗时。** 每种输入 6 对独立进程，取中位数；表内每格均为**个 / B，已除以节点数**。

## GC 后仍在树上的增量（N=64）

| 复用声明 | 原 Div | 新 Div | 新 − 原 | Flutter | 新 − Flutter |
|---|---:|---:|---:|---:|---:|
| sized | 33.93 / 3040.12 | 27.51 / 2527.12 | -6.42 / -513 | 25.33 / 2032.38 | 2.23 / 498.5 |
| color | 34.95 / 3110.75 | 28.93 / 2582.12 | -6.18 / -532.12 | 49.59 / 4023.5 | -20.66 / -1369.62 |
| text | 66.96 / 5102 | 66.23 / 4984.12 | -1.44 / -158 | 71.27 / 4992.5 | -5.05 / -7.5 |
| leaf | 28.62 / 2664.12 | 25.51 / 2495.12 | -3.11 / -169 | 25.38 / 2036.38 | 0.12 / 458.75 |

定尺寸盒与官方单盒仍有差距。加背景时官方是两层，不能把节省的对象都算给解析器；文字保留了一个文字引擎和一个主画笔。文本相对 Flutter 的留存接近，并不表示挂载过程也近似。

## 挂载后、再次 GC 前的净新增近似（N=64）

| 复用声明 | 原 Div | 新 Div | 新 − 原 | Flutter | 新 − Flutter |
|---|---:|---:|---:|---:|---:|
| sized | 340.14 / 13416.88 | 201.2 / 9011.88 | -138.93 / -4404.62 | 213.24 / 8908.38 | -11.94 / 110.88 |
| color | 367.86 / 13873.38 | 225.96 / 9453.88 | -140.91 / -4419.5 | 388.16 / 16180.75 | -160.56 / -6622.75 |
| text | 544.78 / 22233.5 | 528.76 / 21105.38 | -16.01 / -1128.12 | 444.12 / 19255.88 | 84.6 / 1848.62 |
| leaf | 319.46 / 12358.62 | 200.29 / 8998.25 | -119.23 / -3362.12 | 214.3 / 8927 | -14.01 / 71.25 |

`sized` 是 48 × 8 和 SizedBox；`color` 同尺寸加背景，对照 SizedBox → ColoredBox；`text` 是单行 Ag 和 Text；`leaf` 是两侧无尺寸的空盒，不能代替非空用例。

## 哪些对象发生了变化？

| 场景 / 类型 | 挂载旧 | 挂载新 | 留存旧 | 留存新 |
|---|---:|---:|---:|---:|
| sized / `RenderDiv` | 1 / 640 | 1 / 640 | 1 / 640 | 1 / 640 |
| sized / `DivElement` | 1 / 224 | 1 / 224 | 1 / 224 | 1 / 224 |
| sized / `ResolvedStyle` | 1 / 96 | 0 / 0 | 1 / 96 | 0 / 0 |
| sized / `ResolvedBox` | 1 / 224 | 0 / 0 | 1 / 224 | 0 / 0 |
| sized / `Dimension` | 2 / 64 | 0 / 0 | 2 / 64 | 0 / 0 |
| sized / `BoxStyleBuffer` | 1 / 224 | 0 / 0 | 0 / 0 | 0 / 0 |
| sized / `ResolvedStyleBuilder` | 1 / 112 | 0 / 0 | 0 / 0 | 0 / 0 |
| color / `_PaintController` | 1 / 96 | 0 / 0 | 1 / 96 | 0 / 0 |
| text / `TextEngine` | 1 / 160 | 1 / 160 | 1 / 160 | 1 / 160 |
| text / `TextPainter` | 1 / 224 | 1 / 224 | 1 / 224 | 1 / 224 |

这些都是**复用同一声明**的稳态增量。首次编译的稀疏字段表和默认继承输入下的静态结果跟随声明身份，已在空树 B 之前创建；`0` 不是“从未创建”。没有持有树的全局强引用表，父快照、变量、变体不能借用另一组输入的结果。背景进入图片、阴影等路径后仍可按需创建控制器。完整直方图包括框架语义对象、列表、JIT 指令等，不能用表中几行相加代替总数。

## 批量敏感性：新 − 原，按 32 / 64 / 128 列出

| 场景 | 挂载个数 | 挂载 B | 留存个数 | 留存 B |
|---|---:|---:|---:|---:|
| sized | -161.8 / -138.93 / -112.84 | -4594 / -4404.62 / -3836.12 | -6.25 / -6.42 / -6.34 | -488 / -513 / -497.44 |
| color | -192.38 / -140.91 / -115.33 | -6173.25 / -4419.5 / -4447.38 | -10.08 / -6.18 / -6.59 | -1106.5 / -532.12 / -579.5 |
| text | -13.73 / -16.01 / -12.26 | -1072.25 / -1128.12 / -825.75 | -1.12 / -1.44 / -0.78 | -106.25 / -158 / -66.69 |
| leaf | -147.47 / -119.23 / -95.23 | -3930.5 / -3362.12 / -2977.44 | -3.45 / -3.11 / -3.16 | -222.5 / -169 / -167.25 |

## 如何复核

在本目录运行 `dart ../report.dart --heap heap.jsonl.gz`。每行一个场景和批量，`perNode["@total"]` 或 `perNode["RenderDiv"]` 的外层顺序见 `columns`，内层依次为挂载个数、挂载字节、留存个数、留存字节。直接对未舍入的进程对求差再取中位数，**不是相减表中两个中位数**。

1. 两个隔离工作区分别取上述库代码，使用相同的 `b35d8e7c` 版测量入口、`cases.dart` 和 `observer.dart`。常驻 Directionality → ValueListenableBuilder → Column；文本两边还有相同 DefaultTextStyle、无缩放。视口 400 × (N × 10)，文本 400 × (N × 24)，DPR 1。
2. `MOUNT_HEAP=1`、`MOUNT_STAGE=frame`、`MOUNT_DEPTH=0`；`MOUNT_PAIR` 和 `MOUNT_N` 取表中值。进程对 0…5，按旧新、新旧、新旧、旧新循环；偶数 `MOUNT_ORDER=normal` 依次空树、官方、Div，奇数 `reverse`。先运行设置与堆协议准备，不把 JIT 初始化差额当逐行成本。每侧一次样本单独拉起 VM。
3. 为避免重复编译挤占 10 秒上限，使用 Flutter 测试所用的 frontend_server（`--target=flutter --enable-asserts --track-creation-locations`、flutter_patched_sdk）分别预编译 `first_mount_test.dart` 为 kernel。用 SDK 的 `flutter_tester` 加 `--vm-service-port=0 --enable-checked-mode --verify-entry-points --enable-software-rendering --skia-deterministic-rendering --enable-dart-profiling --non-interactive --use-test-fonts --disable-asset-fonts`，传工作区 `--packages`、`--flutter-assets-dir` 及 kernel；`FLUTTER_TEST=true`、`APP_NAME=benchmarks`，不启动 DDS。编译和观测进程不在被采样的 isolate 中。
4. B = 空树 GC 后，M = 挂载后，L = 保持挂载再次 GC 后。M−B、L−B 先扣同进程空树；B→M 有 GC 的 35 次采样无效，重采原因在 `excluded`。最终 4 × 3 × 6 × 2 = 144 个进程，6.25 秒以内。每份都检查两次 GC、真实 DivElement / RenderDiv 数、布局次数，以及各类之和。历史试跑和编译超时不合并。
