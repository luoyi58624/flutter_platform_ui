# 最近的 DivElement：沿树找，还是查 Scope？

Windows Release 下，**直接父级到第 3 层，沿树找在 8 个进程里都更快；第 5～6 层接近；第 7～100 层每次都是查 Scope 更快**。这是同一棵树反复读取的结果，不是建议在第 6 层切换算法。

[逐层数据和各进程读数](lookup_results.csv) · [共用场景与 Release 入口](lookup.dart) · [Flutter 测试](lookup_test.dart) · [包含变量读取与订阅的另一组基准](READS.md)

## 结果

单位 **ns/次**。第 1 层是直接父级，第 3 层中间隔两个 Padding。注入分支在相同的业务层次上额外挂一层 Scope。第 101 层是补充对照，覆盖中间隔 100 个 Padding 的情况。

| 层数 | Release 注入 | Release 沿树 | 配对差值 | 沿树更快的进程 | Debug 注入 | Debug 沿树 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 32.1 | 19.7 | -11.4 | 8/8 | 25.2 | 27.8 |
| 2 | 32.1 | 22.4 | -9.9 | 8/8 | 25.7 | 34.9 |
| 3 | 32.1 | 25.0 | -6.7 | 8/8 | 26.1 | 44.0 |
| 4 | 31.8 | 27.4 | -3.6 | 7/8 | 26.2 | 53.7 |
| 5 | 31.8 | 30.1 | -1.7 | 6/8 | 26.1 | 65.0 |
| 6 | 32.1 | 32.4 | 0.2 | 3/8 | 25.8 | 75.6 |
| 7 | 32.7 | 35.9 | 3.3 | 0/8 | 26.0 | 92.5 |
| 8 | 31.9 | 38.8 | 6.6 | 0/8 | 25.0 | 103.0 |
| 9 | 32.1 | 41.2 | 8.9 | 0/8 | 25.2 | 112.5 |
| 10 | 32.5 | 43.9 | 11.5 | 0/8 | 26.0 | 124.3 |
| 11 | 32.1 | 46.6 | 14.0 | 0/8 | 25.9 | 136.1 |
| 20 | 31.4 | 72.4 | 39.8 | 0/8 | 25.7 | 236.4 |
| 30 | 30.8 | 96.3 | 68.3 | 0/8 | 25.9 | 352.2 |
| 50 | 32.3 | 163.0 | 130.2 | 0/8 | 25.7 | 558.6 |
| 100 | 27.9 | 265.0 | 237.3 | 0/8 | 27.3 | 1134.7 |
| 101 | 27.8 | 264.0 | 237.7 | 0/8 | 26.5 | 1138.5 |
| 未命中（14 个祖先） | 20.1 | 48.2 | 27.5 | 0/8 | 18.8 | 124.4 |

第 10 层连续查找 10,000 次，按配对差值折算，沿树找约多 0.115 ms；第 100 层约多 2.37 ms。实际开销取决于最近 Div 的距离和查找次数，而不是页面总深度。无 Div 祖先时沿树查找必须走到根。

## 测了什么

- 注入：`StyleContext(context).element` 通过[实际作用域](../../../../../../core_widgets/lib/src/cores/div/style/internal/dependency_scope.dart)定位宿主，包含取回宿主和检查挂载状态。不重复执行 `Div.of` 仅在 Debug 下的祖先断言。未命中使用 `Div.maybeOf`。
- 沿树：测试专用 DivElement 在 `updateChild` 跳过作用域的挂载，再用 `visitAncestorElements` 查到首个 `DivElement` 即停止。两个分支独立挂载同一份声明，计时前检查实际层数和注入是否缺席，每批核对返回的宿主。
- 只测已挂载的热查找，包含循环、调用与身份比较，不计构建、布局、变量查表、登记依赖和通知。测试分支没有替代普通 Widget 离树退订或 `InheritedTheme.capture`，不能据此认定删掉 Scope 后整帧会更快。

## 复测与统计

2026-12-28，Windows x64，Ryzen 7 5800H，Flutter 3.50.3 / Dart 3.14.3，内核 `c320ad8f`。每进程每层每路径先预热 7 批，再取 21 批，每批 2,000 次。深度顺序每轮反转，路径顺序每两轮反转。每批按 Stopwatch ticks 换算，取批次 P50 除以 2,000，不是单次延迟分位数。

CSV 中 `win1…4` 是默认调度的 Windows Release AOT，`p1…4` 用同一程序并将本次进程亲和性设为 `0x100`，`jit1…4` 是 Debug flutter_tester。每组按正、反、正、反独立启动。各路径列分别取进程中位数；差值和比值先在同进程内算「沿树 − 注入」和「沿树 / 注入」，再取中位数，不等于直接对表中两列做运算。机器有并行负载，不同进程的绝对值有波动。不要用 Debug 估计 Release，也不要外推到 Web 或其他设备。

在 `packages/benchmarks` 目录，解析依赖后运行：

```powershell
flutter test --no-pub --no-test-assets --concurrency=1 -r expanded test/src/cores/div/get_var/lookup_test.dart
```

本次 Debug 先用 Flutter frontend_server 预编译测试再启动 flutter_tester。Release 用 Windows SDK 的 Flutter Release 引擎、AOT 快照和不显示窗口的 240 × 120 视图，首帧后采样。复测相同 Dart 场景也可在独立工作副本的 `docs` 目录构建桌面程序：

```powershell
flutter build windows --release --no-pub --target ../packages/benchmarks/test/src/cores/div/get_var/lookup.dart
```

启动 `build/windows/x64/runner/Release/docs.exe` 前将 `DIV_LOOKUP_LOG` 设为本次临时目录内的新 JSONL 路径。程序写完结果自动退出。两个入口均可用 `DIV_LOOKUP_REVERSE=1` 反转起始顺序。
