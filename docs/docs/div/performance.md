# 挂载性能：100 行

先选「宽高」「背景色」或「文字」，再选 **Flutter**，打开「挂载 100 行」。点 **Div** 会先退回空占位，再打开一次开关，对照两边的读数。每次只测你选中的一边，不自动预热或循环。

<flutter-preview name="divPerformance">

::: code-group

<<< @/../lib/examples/div/performance.dart#measure [计时起止]

<<< @/../lib/examples/div/performance.dart#rows [对照组件]

<<< @/../lib/examples/div/performance.dart [完整示例]

:::

</flutter-preview>

| 场景 | Flutter 每行 | Div 每行 |
| --- | --- | --- |
| 宽高 | `SizedBox(width: 48, height: 8)` | `Style(width: 48, height: 8)` |
| 背景色 | 同样大小的 `SizedBox` 包住 `ColoredBox` | 同样大小的 `Style` 加上 `bgColor` |
| 文字 | `Text('Ag')` | `Div(child: 'Ag')`，两边都是 15 号字、1.2 倍行高、最多一行，关闭字号缩放 |

「宽高」只有尺寸，没有底色，挂载后看起来仍是空白。选「背景色」可以看到连续的蓝色块，选「文字」可以滚动查看全部 100 行。这里用普通 `Column` 一次挂载全部行，不是滑到哪一行才创建哪一行。

## 数字怎么算？

每次从 `EmptyWidget` 开始。打开开关时，先准备好包含 100 行的 `Column`，这一步不计时。下一帧开始时启动秒表、换入这棵树，到这一帧的 `addPostFrameCallback` 停表。关闭只卸载，不计时；再次打开会更新这一项的读数，不取平均。

读数是该帧内从切换到框架完成绘制提交的耗时，包含同一帧的其他界面工作，不含等待下一帧和 GPU 显示完成的时间。它不是 Style 解析耗时。两边共用当前进程，第二次点击也不等于重启应用后的第一次。

## 在本机运行

在仓库的 `docs` 目录下执行以下命令，直接打开这个示例。要比较首次进入的开销，每次重新启动后只测一边，保持设备与窗口大小一致。

```sh
flutter run --profile -d windows --route /divPerformance
```
