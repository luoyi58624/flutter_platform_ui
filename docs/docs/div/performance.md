# 挂载性能：100 行

点击「开始测试」，依次测量宽高、背景色、文字和按钮。每组先测 Flutter 官方组件，前三组与 `Div` 对比，最后一组与 `core_widgets` 的 `Button` 对比。**每项挂载 100 行，只测一次，不预热。** 首次测量前表格用「—」占位，复测时保留上轮数据，八项测完后一起更新。

<flutter-preview name="divPerformance">

::: code-group

<<< @/../lib/examples/div/performance.dart#measure [计时起止]

<<< @/../lib/examples/div/performance.dart#rows [对照组件]

<<< @/../lib/examples/div/performance.dart#buttons [两种按钮]

<<< @/../lib/examples/div/performance.dart [完整示例]

:::

</flutter-preview>

**耗时差** = `(被测组件耗时 − Flutter 耗时) / Flutter 耗时 × 100%`。例如按钮行的 `-10%` 表示 `Button` 比 Flutter 组合少用时 10%，`+30%` 表示多用时 30%。Flutter 读数为零时显示 `—`。

比较两个版本时，优先看同一行的**耗时差**。如果各测了几轮，先算每轮的百分比，再比较两个版本各自的百分比中位数，并保留每轮读数。不要拿不同轮次的毫秒数相除。CPU 负载同时影响两边时，比值能抵消部分波动；但两边分两帧测量，只有一帧被其他任务拖慢时，比值也会失真。

| 场景 | Flutter 每行 | Div / Button 每行 |
| --- | --- | --- |
| 宽高 | `SizedBox(width: 48, height: 8)` | `Div(style: .new(width: 48, height: 8))` |
| 背景色 | 同样大小的 `SizedBox` 包住 `ColoredBox` | 同样大小的 `Div` 加上 `bgColor` |
| 文字 | `Text('Ag')` | `Div(child: 'Ag')`，两边都是 15 号字、1.2 倍行高、最多一行，关闭字号缩放 |
| 按钮 | `SizedBox` → `DecoratedBox` → `Padding` → `Center` → `Text`，外层用 `Semantics`、`Focus` 和 `GestureDetector` | `Button` 用 `style` 设置外观，`child: '确认'` |

两种按钮都是 **112 × 44**，左右内边距各 16、上下各 8，圆角半径 8，背景色 `#2563EB`。白色「确认」单行居中，字号 14、字重 600、行高 1.2 倍。两边都设置了点击回调、焦点和按钮语义，只测挂载，不模拟点击。

## 数字怎么算？

每项用普通 `Column` 一次挂载全部 100 行。100 行复用同一份 Widget 声明，但各自挂载独立节点，不包含创建 100 份声明的耗时。

点击按钮后的第一帧用 `EmptyWidget` 占位。之后每项之间都留一帧空占位，确保上一项已卸载。等待空帧和准备包含 100 行的 `Column` 都不计时。下一帧开始时启动秒表、换入这棵树，到这一帧的 `addPostFrameCallback` 停表。

读数是该帧内从切换到框架完成绘制提交的耗时，包含同一帧的其他界面工作，不含等待下一帧和 GPU 显示完成的时间。它不是 Style 解析耗时。八项共用一个进程，每项都重新挂载节点，但不是八次独立的应用冷启动。

## 在本机运行

在仓库的 `docs` 目录下执行以下命令，直接打开这个示例。比较不同版本时，请保持设备、窗口大小和运行模式一致。

```sh
flutter run --profile -d windows --route /divPerformance
```
