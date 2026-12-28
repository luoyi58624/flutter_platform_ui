# DivElement 直接继承：两版实测

**收益集中在直接嵌套的 Div。** 100 组 `Div(child: Div())` 少 100 个 Element，首挂耗时降低 21.7%，改宽更新降低 12.3%。普通 Builder 不持有父级引用，重复查找会随距离变慢：相隔 10 层时，读取已订阅的变量多用约 18 ns，100 层多用约 485 ns。

[基准代码](bench.dart) · [Flutter 测试](bench_test.dart) · [24 个进程的原始结果](results.jsonl) · [逐层查找算法对照](../get_var/LOOKUP.md)

## 挂载、更新与变量传播

左侧为旧版 `b9b5d1df`，右侧为新版 `770acf67`。时间单位 **μs / 100 组**，不含布局、绘制和卸载。RenderObject 数量两版相同。

| 每组结构 | Element 数 | RenderObject 数 | 首挂 | 改宽更新 | 只改根变量 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Div → Div | 305 → 205 | 203 | 111.45 → 87.30 | 354.70 → 311.20 | 37.50 → 34.05 |
| Div → 3 × Padding → Div | 605 → 605 | 503 | 175.85 → 173.55 | 398.65 → 380.85 | 37.90 → 36.80 |
| Div → SizedBox | 305 → 305 | 203 | 87.95 → 85.05 | 188.70 → 173.30 | 18.25 → 17.35 |
| Div → Builder（订阅变量） | 405 → 405 | 203 | 122.65 → 122.90 | 189.35 → 175.40 | 37.60 → 35.10 |

- 公共外框是 RenderObjectToWidgetAdapter → Directionality → Div → Column。直接嵌套组共 201 个 Div。新版外层 Div 仍为普通 Widget 子树保留一个共享退订节点，100 对直接父子之间不再插入节点。
- 每批先挂载预建声明，再把行内所有 Div 的宽度从 6 改为 7，最后复用同一份 Column，仅把根变量 `#k` 从 1 改为 2。Builder 组额外核对每轮读取次数和值，确保变量变化确实触发了重建。
- 普通 Widget 子树仍可能用 KeyedSubtree 保留动态焦点切换时的身份。间隔三个 Padding 的组没有减少 Element，首挂只差约 1.3%；Builder 组的首挂基本持平。上述变化不代表整帧加速。

## 已挂载后的重复读取

单位 **ns / 次**。测 `Div.of(context).element` 和 `Div.of(context).getVar<int>(#k)`，而不是只返回上下文的 `Div.of`。层数按业务结构计算：1 层表示直接 child，10 层表示中间 9 个 Padding，不计内部辅助节点。

| 读取者 | 层数 | 定位 element | getVar（已订阅） | getVar 新版更快的组数 |
| --- | ---: | ---: | ---: | ---: |
| DivElement | 1 | 22.40 → 10.02 | 57.32 → 43.03 | 11/12 |
| DivElement | 3 | 22.12 → 10.72 | 57.21 → 44.37 | 8/12 |
| DivElement | 10 | 22.12 → 10.10 | 57.20 → 43.16 | 11/12 |
| DivElement | 100 | 22.30 → 10.01 | 57.26 → 42.44 | 10/12 |
| Builder | 1 | 22.67 → 20.96 | 57.01 → 58.33 | 7/12 |
| Builder | 3 | 22.14 → 25.99 | 57.90 → 63.10 | 1/12 |
| Builder | 10 | 22.46 → 41.16 | 59.84 → 77.53 | 2/12 |
| Builder | 100 | 22.51 → 468.48 | 56.77 → 542.04 | 0/12 |

DivElement 挂载或换父时建立父边，重复读取直接使用父引用。普通 Builder 每次沿 Element 树定位最近的 Div。读取轮询 8 个独立宿主，每批 4,096 次，含循环、调用和结果身份校验；首次订阅发生在预热期。表中的层数不是变量键数，也不是整页深度。

## 方法与复测

2026-12-29，Windows x64，Ryzen 7 5800H，Flutter 3.50.3 / Dart 3.14.3，Release AOT。基准源码相同，分别对两份未改动的 `core_widgets/lib` 编译。不替换 DivElement、查找方法或退订路径。

每版独立启动 12 次，按对交替先后顺序，每两对反转场景顺序。每进程每项预热 7 批、记录 21 批，取批次中位数。上表再取同版 12 个进程的中位数，百分比按两版中位数计算。测试进程使用同一个逻辑处理器（掩码 `0x100`），有其他任务并行，未按快慢删样。小幅差异不宜当作稳定收益。

在 `packages/benchmarks` 下可用缩小的 Debug 用例检查数量、宿主身份、变量值和重建次数：

```powershell
flutter test --no-pub --no-test-assets --concurrency=1 -r expanded test/src/cores/div/inheritance/bench_test.dart
```

复测 Release 时，在两个独立工作副本中放入同一份 [bench.dart](bench.dart)，分别解析依赖，在各自 `docs` 目录构建：

```powershell
flutter build windows --release --no-pub --target ../packages/benchmarks/test/src/cores/div/inheritance/bench.dart
```

每次启动前指定 `DIV_INHERITANCE_LOG` 为新的临时 JSON 文件路径，`DIV_INHERITANCE_REVERSE` 设为 0 或 1。入口在首帧后使用独立的 BuildOwner 同步构建测试树，写完即退出。归档中的每行按启动顺序记录组号、版本、方向和该次输出的 `data`。
