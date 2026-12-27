# 挂载性能：100 行

点一次 **全部测试**，按「宽高 → 背景色 → 文字」的顺序，每组先测 Flutter，再测 Div。**每项挂载 100 行，只测一次，不预热。** 六项跑完后，表格一起显示两边的耗时和差值。

<flutter-preview name="divPerformance">

::: code-group

<<< @/../lib/examples/div/performance.dart#measure [计时起止]

<<< @/../lib/examples/div/performance.dart#rows [对照组件]

<<< @/../lib/examples/div/performance.dart [完整示例]

:::

</flutter-preview>

**耗时差** = `(Div 耗时 − Flutter 耗时) / Flutter 耗时 × 100%`。例如 `+30%` 表示 Div 多用时 30%，`-10%` 表示少用时 10%。缺少读数或 Flutter 读数为零时显示 `—`。

要单独复测，点选表格中的一个耗时格，再打开「挂载 100 行」。这时只更新选中的格子，并保留样本供查看。关闭开关只卸载，不计时。

| 场景 | Flutter 每行 | Div 每行 |
| --- | --- | --- |
| 宽高 | `SizedBox(width: 48, height: 8)` | `Style(width: 48, height: 8)` |
| 背景色 | 同样大小的 `SizedBox` 包住 `ColoredBox` | 同样大小的 `Style` 加上 `bgColor` |
| 文字 | `Text('Ag')` | `Div(child: 'Ag')`，两边都是 15 号字、1.2 倍行高、最多一行，关闭字号缩放 |

「宽高」只有尺寸，没有底色，挂载后看起来仍是空白。选「背景色」可以看到连续的蓝色块，选「文字」可以滚动查看全部 100 行。这里用普通 `Column` 一次挂载全部行，不是滑到哪一行才创建哪一行。

## 数字怎么算？

每项先切回 `EmptyWidget`，等这一帧结束，确保上一项已卸载。然后准备包含 100 行的 `Column`，这两步都不计时。下一帧开始时启动秒表、换入这棵树，到这一帧的 `addPostFrameCallback` 停表。再次点击「全部测试」会用新一轮的读数覆盖旧值，不取平均。

读数是该帧内从切换到框架完成绘制提交的耗时，包含同一帧的其他界面工作，不含等待下一帧和 GPU 显示完成的时间。它不是 Style 解析耗时。六项共用一个进程，每项都重新挂载节点，但不是六次独立的应用冷启动。

## 在本机运行

在仓库的 `docs` 目录下执行以下命令，直接打开这个示例。要比较首次进入的开销，每次重新启动后只测一边，保持设备与窗口大小一致。

```sh
flutter run --profile -d windows --route /divPerformance
```
