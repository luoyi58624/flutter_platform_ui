# Windows 平滑滚轮：静止鼠标下的行悬停

**滚动中不再逐行点亮，停稳后只求值一次落点行。** 两种内容的帧尾耗时均在 6 轮对照中下降。表格仍需布局、挂载和绘制新行，帧尾的降幅不能当作整帧或 FPS 的增幅。

这里补测的是 [事件分派](../../div/event/README.md) 与 [手指滑动](../virtual/README.md) 都没覆盖的组合：鼠标已经在行内，位置不变，滚轮让内容从指针下连续经过。只发滚轮信号而不先接入鼠标，不能复现帧尾悬停检查。

## 悬停工作量

[hover_test.dart](hover_test.dart) 通过 `BenchmarkProbe.onCascade` 只计处于 hovered 且匹配目标悬停背景色的行进入 `resolve` 的次数。不计鼠标初次进入；不是对所有事件、重建数或不同文件数的统计。

| 1,000 行 | 旧版：采样期 / 含停稳 | 新版：采样期 / 含停稳 |
| --- | ---: | ---: |
| 常驻列表 | 134 / 134 | 0 / 1 |
| 四列虚拟表格 | 133 / 133 | 0 / 1 |

旧版在采样期内已激活落点，不能再加一次。新版沿用原有 150 ms 续滚等待，结束后重新命中。测试还断言最后亮起的行确实包含鼠标位置，移除鼠标后不再悬停。工作量在 Flutter 测试环境测，下面的 Profile 程序不安装探针。

## Windows Profile 实测

对比 `67e62a87` → `0b6a5f2a`，两个提交之间只有本次滚轮改动。Windows 10 Pro 19044，Ryzen 7 5800H，Flutter 3.50.3（493b58a7），Dart 3.14.3，DPR 1.75，语义开启。非输入桌面、Windows x64 Profile AOT、独立进程，使用 `EventEngin.root`。引擎报告的 165 Hz 是显示参数，不是实测帧率。

| 内容 | 区间（µs） | P50 前 → 后 | 变化 | P95 前 → 后 | 变化 | 耗时下降轮数 P50 / P95 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 列表 | 帧尾 | 74 → 18 | −75.7% | 115.5 → 32 | −72.3% | 6 / 6 |
| 列表 | UI | 266.5 → 232 | −12.9% | 424.5 → 441.5 | +4.0% | 5 / 4 |
| 列表 | 栅格 | 1167.5 → 1130 | −3.2% | 1638 → 1630 | −0.5% | 4 / 2 |
| 表格 | 帧尾 | 96 → 19.5 | −79.7% | 199 → 36 | −81.9% | 6 / 6 |
| 表格 | UI | 1519 → 1493.5 | −1.7% | 2354 → 1948.5 | −17.2% | 3 / 4 |
| 表格 | 栅格 | 1780.5 → 1730 | −2.8% | 2660 → 2233.5 | −16.0% | 3 / 4 |

- [场景](fixture.dart)：640 × 512 逻辑像素，行高 24，列表为常驻文字 Div，表格为四列文字、固定 32 高表头，不含文件 I/O、图标或图片解码。鼠标固定在 (120, 254)，每 64 ms 一格 +120，共 32 格，经过实际滚轮加速和插值，终点 14,100。两组均预热 24 帧、回到零点、采样 138 帧。
- [时钟与区间](profile.dart)：只给动画传入固定 16 ms 步长以对齐位移；实际引擎帧和耗时未模拟。帧尾用 `Timeline.now` 从预注册的帧尾回调量到 MouseTracker 后的回调，包含同期其他回调，不是单函数自耗时。UI 和栅格分别取同一帧号的 `FrameTiming.buildDuration` 和 `rasterDuration`，三列不相加。未计入帧外滚轮信号分派、停稳恢复或桌面合成。
- [统计](report.dart)：每轮交替新旧及场景顺序，两个版本 × 两种内容 × 六轮 × 138 帧，共 3,312 帧，逐帧滚动位置一致。每个进程先按最近秩取 P50、P95，再各自取六轮中位数；下降轮数比较同轮新旧值。列表 UI 的 P95 略升，表格 UI 和栅格的 P50 只有半数轮次下降，不能认定整体帧耗时稳定改善。

## 复现

仓库根目录，PowerShell 7。先从[原始记录](frames.jsonl.gz)离线重算，或只检查悬停次数：

```powershell
$wheel = 'packages/benchmarks/test/src/cores/scroll/wheel'
dart "$wheel/report.dart" "$wheel/frames.jsonl.gz"
Push-Location packages/benchmarks
try {
  foreach ($name in 'list', 'table') {
    flutter test --no-pub --plain-name $name test/src/cores/scroll/wheel/hover_test.dart
  }
} finally { Pop-Location }
```

重新采样需要本地已缓存 Flutter 依赖和 Windows 编译环境。在一次性 PowerShell 会话中执行；[构建脚本](../virtual/build.ps1)用指定提交的内核和当前工作树的同一份滚轮基准。每个版本的目录必须不存在。复算后只需保留归档，清理本次隔离目录。

```powershell
$wheel = 'packages/benchmarks/test/src/cores/scroll/wheel'
$v = 'packages/benchmarks/test/src/cores/scroll/virtual'
$work = "D:\.temp\wheel-$([guid]::NewGuid().ToString('N'))"
$before = & "$v/build.ps1" -Wheel -Revision 67e62a87 -Work "$work/before"
$after = & "$v/build.ps1" -Wheel -Revision 0b6a5f2a -Work "$work/after"
foreach ($i in 0..5) {
  $order = if ($i % 2) { $after, $before } else { $before, $after }
  foreach ($run in $order) {
    & "$v/record.ps1" @run -Rounds @($i) -Sizes 1000 -Scenes list,table
  }
}
dart "$wheel/report.dart" $before.Output $after.Output "$work/frames.jsonl.gz"
```
